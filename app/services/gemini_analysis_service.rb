class GeminiAnalysisService
  class EmptyPortfolioError < StandardError; end
  class ApiError < StandardError; end

  STABLECOINS = %w[USDC USDT DAI].freeze
  CORE_MAJORS = %w[BTC ETH].freeze

  def initialize(
    portfolio,
    api_key: :not_provided,
    model: nil,
    coin_gecko_service: CoinGeckoService.new
  )
    @portfolio = portfolio
    @ai_client = AiProviderClient.new(api_key: api_key, model: model)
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
    return build_heuristic_analysis(valuation) unless @ai_client.configured?

    request_live_ai_analysis(valuation)
  rescue StandardError => e
    Rails.logger.warn("[GeminiAnalysisService] Falling back to quantitative heuristic analysis: #{e.class} - #{e.message}")
    build_heuristic_analysis(valuation)
  end

  def request_live_ai_analysis(valuation)
    parsed = @ai_client.generate_json(prompt: build_prompt(valuation), temperature: 0.3)

    recommendation = parsed["recommendation"].to_s.strip
    raise ApiError, "Empty recommendation from AI API" if recommendation.blank?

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

      Respond strictly as a raw JSON object (no markdown fences) with these exact keys:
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

    breadth_factor = [ distinct_assets * 14, 45 ].min
    balance_factor = ((1.0 - hhi) * 65).round
    diversification_score = clamp_score(breadth_factor + balance_factor)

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
