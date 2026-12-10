require "net/http"
require "openssl"
require "json"

class GeminiAnalysisService
  class EmptyPortfolioError < StandardError; end
  class ApiError < StandardError; end

  GEMINI_ENDPOINT_TEMPLATE = "https://generativelanguage.googleapis.com/v1beta/models/%<model>s:generateContent".freeze
  STABLECOINS = %w[USDC USDT DAI].freeze
  CORE_MAJORS = %w[BTC ETH].freeze

  def initialize(
    portfolio,
    api_key: ENV["GEMINI_API_KEY"],
    model: ENV.fetch("GEMINI_MODEL", "gemini-2.5-flash"),
    coin_gecko_service: CoinGeckoService.new
  )
    @portfolio = portfolio
    @api_key = api_key
    @model = model
    @coin_gecko_service = coin_gecko_service
  end

  def call
    unless @portfolio.ready_for_analysis?
      raise EmptyPortfolioError, "Portfolio requires at least one holding before analysis."
    end

    valuation = PortfolioValuationService.new(@portfolio, coin_gecko_service: @coin_gecko_service).call
    attributes = fetch_analysis_attributes(valuation)

    @portfolio.ai_reports.create!(
      risk_score: clamp_score(attributes[:risk_score]),
      diversification_score: clamp_score(attributes[:diversification_score]),
      recommendation: attributes[:recommendation].to_s.strip
    )
  end

  private

  def fetch_analysis_attributes(valuation)
    return build_heuristic_analysis(valuation) if @api_key.blank?

    request_gemini_analysis(valuation)
  rescue StandardError => e
    Rails.logger.warn("[GeminiAnalysisService] Falling back to quantitative heuristic analysis: #{e.class} - #{e.message}")
    build_heuristic_analysis(valuation)
  end

  def request_gemini_analysis(valuation)
    endpoint = format(GEMINI_ENDPOINT_TEMPLATE, model: @model)
    uri = URI(endpoint)

    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = true
    http.verify_mode = OpenSSL::SSL::VERIFY_PEER
    http.cert_store = OpenSSL::X509::Store.new.tap(&:set_default_paths)
    http.open_timeout = 8
    http.read_timeout = 15

    request = Net::HTTP::Post.new(uri)
    request["Content-Type"] = "application/json"
    request["x-goog-api-key"] = @api_key
    request.body = {
      contents: [
        {
          parts: [
            { text: build_prompt(valuation) }
          ]
        }
      ],
      generationConfig: {
        responseMimeType: "application/json",
        temperature: 0.3
      }
    }.to_json

    response = http.request(request)
    raise ApiError, "Gemini API HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)

    body = JSON.parse(response.body)
    raw_text = body.dig("candidates", 0, "content", "parts", 0, "text").to_s
    cleaned_json = raw_text.gsub(/\A```(?:json)?\s*|\s*```\z/m, "").strip
    parsed = JSON.parse(cleaned_json)

    recommendation = parsed["recommendation"].to_s.strip
    raise ApiError, "Empty recommendation from Gemini API" if recommendation.blank?

    {
      risk_score: Integer(parsed["risk_score"]),
      diversification_score: Integer(parsed["diversification_score"]),
      recommendation: recommendation
    }
  end

  def build_prompt(valuation)
    holdings_lines = valuation.holdings_breakdown.map do |item|
      "- #{item.coin_symbol}: qty=#{item.quantity.to_f}, cost_price=$#{item.purchase_price.to_f}, " \
        "market_price=$#{item.market_price.to_f}, value=$#{item.current_value.to_f}, " \
        "weight=#{item.allocation_percentage.to_f}%, pnl=$#{item.profit_loss.to_f} (#{item.profit_loss_percentage.to_f}%)"
    end.join("\n")

    <<~PROMPT
      You are an institutional digital-asset portfolio analyst advising an investment club (simulated educational data).
      Analyze the portfolio "#{@portfolio.name}":
      Total Cost Basis: $#{valuation.total_cost.to_f}
      Current Market Value: $#{valuation.total_value.to_f}
      Total Profit/Loss: $#{valuation.profit_loss.to_f} (#{valuation.return_percentage.to_f}%)
      Holdings:
      #{holdings_lines}

      Respond strictly as a JSON object with these exact keys:
      - "risk_score": integer from 1 to 100 (higher = riskier)
      - "diversification_score": integer from 1 to 100 (higher = better diversified)
      - "recommendation": concise 3-4 sentence actionable portfolio assessment covering concentration, volatility exposure, and rebalancing suggestions for educational simulation purposes.
    PROMPT
  end

  def build_heuristic_analysis(valuation)
    weights_by_symbol = Hash.new(BigDecimal("0"))
    valuation.holdings_breakdown.each do |item|
      weights_by_symbol[item.coin_symbol] += (item.allocation_percentage / 100)
    end

    distinct_assets = weights_by_symbol.keys.size
    hhi = weights_by_symbol.values.sum { |w| w * w }.to_f
    top_symbol, top_weight = weights_by_symbol.max_by { |_, w| w } || [ "N/A", 0.0 ]

    stable_share = weights_by_symbol.sum { |sym, w| STABLECOINS.include?(sym) ? w.to_f : 0.0 }
    major_share = weights_by_symbol.sum { |sym, w| CORE_MAJORS.include?(sym) ? w.to_f : 0.0 }
    alt_share = [ 1.0 - stable_share - major_share, 0.0 ].max

    # Diversification: rewards multi-asset spread and low Herfindahl concentration
    breadth_factor = [ distinct_assets * 14, 45 ].min
    balance_factor = ((1.0 - hhi) * 65).round
    diversification_score = clamp_score(breadth_factor + balance_factor)

    # Risk: weighted volatility exposure + concentration penalty
    base_volatility_risk = (stable_share * 15) + (major_share * 58) + (alt_share * 85)
    concentration_penalty = (hhi * 22)
    risk_score = clamp_score((base_volatility_risk + concentration_penalty).round)

    top_pct = (top_weight.to_f * 100).round(1)
    pnl_direction = valuation.profit_loss >= 0 ? "unrealized gain" : "unrealized drawdown"

    recommendation = format(
      "Portfolio '%<name>s' holds %<count>d distinct digital asset(s) valued at $%<val>.2f (%<dir>s of %<ret>.2f%%). " \
      "Your largest exposure is %<top_sym>s at %<top_pct>.1f%% of portfolio value. " \
      "%<action>s (Educational investment club simulation — not financial advice.)",
      name: @portfolio.name,
      count: distinct_assets,
      val: valuation.total_value.to_f,
      dir: pnl_direction,
      ret: valuation.return_percentage.to_f,
      top_sym: top_symbol,
      top_pct: top_pct,
      action: heuristic_action_advice(distinct_assets, top_pct, alt_share, stable_share)
    )

    {
      risk_score: risk_score,
      diversification_score: diversification_score,
      recommendation: recommendation
    }
  end

  def heuristic_action_advice(distinct_assets, top_pct, alt_share, stable_share)
    if distinct_assets == 1 || top_pct >= 65.0
      "Concentration risk is elevated; consider rebalancing single-asset dominance across uncorrelated majors or stable reserves."
    elsif alt_share >= 0.60
      "High-beta altcoin exposure dominates the allocation; introducing core BTC/ETH or stablecoin buffers could dampen drawdown volatility."
    elsif stable_share >= 0.60
      "Capital preservation is strong with high stablecoin liquidity, though upside participation in digital asset cycles remains conservative."
    else
      "Asset weights are reasonably balanced across sectors; maintain periodic rebalancing discipline to lock in relative outperformance."
    end
  end

  def clamp_score(value)
    value.to_i.clamp(1, 100)
  end
end
