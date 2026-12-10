require "net/http"
require "openssl"
require "json"

class GeminiChatService
  class ApiError < StandardError; end

  GEMINI_ENDPOINT_TEMPLATE = "https://generativelanguage.googleapis.com/v1beta/models/%<model>s:generateContent".freeze

  def initialize(
    user:,
    portfolio: nil,
    api_key: ENV["GEMINI_API_KEY"],
    model: ENV.fetch("GEMINI_MODEL", "gemini-2.5-flash"),
    coin_gecko_service: CoinGeckoService.new
  )
    @user = user
    @portfolio = portfolio
    @api_key = api_key
    @model = model
    @coin_gecko_service = coin_gecko_service
  end

  def call(raw_message)
    cleaned = raw_message.to_s.strip
    raise ArgumentError, "Message cannot be blank." if cleaned.blank?

    @user.ai_messages.create!(
      portfolio: @portfolio,
      sender_role: "user",
      content: cleaned
    )

    scoped_portfolios = @portfolio ? [ @portfolio ] : @user.portfolios.includes(:holdings, :ai_reports).to_a
    aggregate = PortfolioValuationService.aggregate_for_portfolios(scoped_portfolios, coin_gecko_service: @coin_gecko_service)
    reply_text = generate_reply(cleaned, scoped_portfolios, aggregate)

    @user.ai_messages.create!(
      portfolio: @portfolio,
      sender_role: "assistant",
      content: reply_text
    )
  end

  private

  def generate_reply(question, portfolios, aggregate)
    return build_local_contextual_reply(question, portfolios, aggregate) if @api_key.blank?

    request_gemini_chat(question, portfolios, aggregate)
  rescue StandardError => e
    Rails.logger.warn("[GeminiChatService] Falling back to contextual responder: #{e.class} - #{e.message}")
    build_local_contextual_reply(question, portfolios, aggregate)
  end

  def request_gemini_chat(_question, portfolios, aggregate)
    endpoint = format(GEMINI_ENDPOINT_TEMPLATE, model: @model)
    uri = URI(endpoint)

    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = true
    http.verify_mode = OpenSSL::SSL::VERIFY_PEER
    http.cert_store = OpenSSL::X509::Store.new.tap(&:set_default_paths)
    http.open_timeout = 8
    http.read_timeout = 15

    recent_history = fetch_recent_history
    contents = recent_history.map do |msg|
      {
        role: msg.user? ? "user" : "model",
        parts: [ { text: msg.content } ]
      }
    end

    request = Net::HTTP::Post.new(uri)
    request["Content-Type"] = "application/json"
    request["x-goog-api-key"] = @api_key
    request.body = {
      systemInstruction: {
        parts: [ { text: build_system_context(portfolios, aggregate) } ]
      },
      contents: contents,
      generationConfig: {
        temperature: 0.4,
        maxOutputTokens: 600
      }
    }.to_json

    response = http.request(request)
    raise ApiError, "Gemini API HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)

    body = JSON.parse(response.body)
    reply = body.dig("candidates", 0, "content", "parts", 0, "text").to_s.strip
    raise ApiError, "Empty response from Gemini API" if reply.blank?

    reply
  end

  def fetch_recent_history
    scope = @user.ai_messages
    scope = scope.where(portfolio_id: @portfolio&.id)
    scope.order(created_at: :desc, id: :desc).limit(10).reverse
  end

  def build_system_context(portfolios, aggregate)
    summary_lines = portfolios.map do |p|
      val = aggregate[:valuations][p]
      latest_report = p.latest_ai_report
      holdings_str = val.holdings_breakdown.map do |h|
        "#{h.coin_symbol}: qty=#{h.quantity.to_f}, cost=$#{h.purchase_price.to_f}, market=$#{h.market_price.to_f}, value=$#{h.current_value.to_f} (#{h.allocation_percentage.to_f}%), pnl=$#{h.profit_loss.to_f}"
      end.join("; ")
      report_str = latest_report ? "Risk=#{latest_report.risk_score}/100, Div=#{latest_report.diversification_score}/100" : "No AI report yet"
      "- Portfolio '#{p.name}': Value=$#{val.total_value.to_f}, Cost=$#{val.total_cost.to_f}, PnL=$#{val.profit_loss.to_f} (#{val.return_percentage.to_f}%), [#{report_str}], Holdings=[#{holdings_str.presence || 'Empty'}]"
    end.join("\n")

    <<~CONTEXT
      You are the PortfolioAnalyst AI Advisor inside an educational multi-tenant investment club SaaS (#{@user.organization.name}).
      Answer the signed-in investor's questions clearly, concisely (3-6 sentences), and grounded in their live simulated portfolio data below.
      Remind users briefly when relevant that all figures are simulated educational data, not financial advice.

      Investor: #{@user.email}
      Aggregate Value: $#{aggregate[:total_value].to_f} | Aggregate Cost: $#{aggregate[:total_cost].to_f} | Aggregate PnL: $#{aggregate[:profit_loss].to_f} (#{aggregate[:return_percentage].to_f}%)
      Portfolios in Context:
      #{summary_lines.presence || "- No portfolios created yet."}
    CONTEXT
  end

  def build_local_contextual_reply(question, portfolios, aggregate)
    if portfolios.empty? || aggregate[:valuations].values.all? { |v| v.holdings_breakdown.empty? }
      return "You don't have any active crypto holdings in #{scope_label} yet. Add a holding (such as BTC, ETH, or SOL) to a portfolio first, and I can analyze your live CoinGecko profit/loss, concentration risk, and diversification! (Simulated educational advisor)"
    end

    all_snapshots = aggregate[:valuations].values.flat_map(&:holdings_breakdown)
    by_coin = all_snapshots.group_by(&:coin_symbol).transform_values do |items|
      {
        value: items.sum(&:current_value).to_d.round(2),
        pnl: items.sum(&:profit_loss).to_d.round(2),
        cost: items.sum(&:total_cost).to_d.round(2)
      }
    end

    total_val = aggregate[:total_value]
    top_coin, top_stats = by_coin.max_by { |_, s| s[:value] }
    top_weight = total_val.positive? ? ((top_stats[:value] / total_val) * 100).round(1) : 0.0
    best_coin, best_stats = by_coin.max_by { |_, s| s[:pnl] }
    worst_coin, worst_stats = by_coin.min_by { |_, s| s[:pnl] }

    q = question.downcase
    focus = if q.match?(/r[ie]sk|volatil|safe|danger|drawdown/)
      "Risk Assessment: Your largest single-asset exposure in #{scope_label} is #{top_coin} at #{top_weight}% of total value ($#{format('%.2f', top_stats[:value])}). " \
      "#{top_weight >= 55 ? 'Because single-asset concentration exceeds 55%, trimming into uncorrelated assets or USDC reserves would reduce drawdown risk.' : 'Your position sizing avoids extreme single-coin dominance, keeping concentration risk moderate.'}"
    elsif q.match?(/diversif|rebalanc|allocat|spread|weight/)
      weights_text = by_coin.sort_by { |_, s| -s[:value] }.map do |sym, s|
        pct = total_val.positive? ? ((s[:value] / total_val) * 100).round(1) : 0.0
        "#{sym} (#{pct}%)"
      end.join(", ")
      "Allocation & Diversification: Across #{by_coin.size} distinct asset(s) in #{scope_label}, your weights are #{weights_text}. " \
      "#{by_coin.size < 3 ? 'Adding 1-2 uncorrelated assets or a stablecoin buffer would strengthen diversification.' : 'Your capital is spread across multiple assets; periodic rebalancing can lock in outperforming positions.'}"
    elsif q.match?(/profit|loss|pnl|perform|gain|return|value|worth/)
      pnl_label = aggregate[:profit_loss] >= 0 ? "an unrealized gain" : "an unrealized loss"
      "Performance Summary: #{scope_label.capitalize} is currently valued at $#{format('%.2f', total_val)} against a $#{format('%.2f', aggregate[:total_cost])} cost basis, representing #{pnl_label} of $#{format('%.2f', aggregate[:profit_loss])} (#{format('%.2f', aggregate[:return_percentage])}%). " \
      "Your strongest contributor is #{best_coin} ($#{format('%+.2f', best_stats[:pnl])}), while #{worst_coin} stands at $#{format('%+.2f', worst_stats[:pnl])}."
    else
      "Portfolio Snapshot (#{scope_label}): You hold #{by_coin.size} distinct asset(s) worth $#{format('%.2f', total_val)} (Net P/L: $#{format('%+.2f', aggregate[:profit_loss])} / #{format('%+.2f', aggregate[:return_percentage])}%), led by #{top_coin} at #{top_weight}% weight. " \
      "Ask me specifically about your risk exposure, diversification weights, rebalancing ideas, or profit/loss drivers! (Set GEMINI_API_KEY for live Gemini LLM reasoning; simulated educational data only.)"
    end

    focus
  end

  def scope_label
    @portfolio ? "portfolio '#{@portfolio.name}'" : "all your portfolios"
  end
end
