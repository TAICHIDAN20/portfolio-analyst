class PortfolioValuationService
  HoldingSnapshot = Data.define(
    :holding,
    :coin_symbol,
    :quantity,
    :purchase_price,
    :market_price,
    :total_cost,
    :current_value,
    :profit_loss,
    :profit_loss_percentage,
    :allocation_percentage
  )

  Valuation = Data.define(
    :portfolio,
    :total_cost,
    :total_value,
    :profit_loss,
    :return_percentage,
    :holdings_breakdown,
    :prices,
    :price_source,
    :fetched_at
  )

  def self.aggregate_for_portfolios(portfolios, coin_gecko_service: CoinGeckoService.new)
    portfolio_list = Array(portfolios)
    all_symbols = portfolio_list.flat_map { |p| p.holdings.map(&:coin_symbol) }.uniq
    prices_meta = coin_gecko_service.fetch_prices_with_meta(all_symbols)

    valuations = portfolio_list.index_with do |portfolio|
      new(portfolio, prices_meta: prices_meta).call
    end

    total_cost = valuations.values.sum(&:total_cost).to_d.round(2)
    total_value = valuations.values.sum(&:total_value).to_d.round(2)
    profit_loss = (total_value - total_cost).round(2)
    return_percentage = total_cost.positive? ? ((profit_loss / total_cost) * 100).round(2) : BigDecimal("0")

    {
      valuations: valuations,
      total_cost: total_cost,
      total_value: total_value,
      profit_loss: profit_loss,
      return_percentage: return_percentage,
      prices: prices_meta[:prices],
      price_source: prices_meta[:source],
      fetched_at: prices_meta[:fetched_at]
    }
  end

  def initialize(portfolio, coin_gecko_service: CoinGeckoService.new, prices_meta: nil)
    @portfolio = portfolio
    @coin_gecko_service = coin_gecko_service
    @prices_meta = prices_meta
  end

  def call
    holdings = @portfolio.holdings.to_a
    meta = @prices_meta || @coin_gecko_service.fetch_prices_with_meta(holdings.map(&:coin_symbol))
    prices = meta[:prices]

    total_cost = holdings.sum(&:total_cost).to_d.round(2)
    total_value = holdings.sum { |h| h.current_value(prices[h.coin_symbol]) }.to_d.round(2)
    profit_loss = (total_value - total_cost).round(2)
    return_percentage = total_cost.positive? ? ((profit_loss / total_cost) * 100).round(2) : BigDecimal("0")

    breakdown = holdings.map do |holding|
      market_price = (prices[holding.coin_symbol] || holding.purchase_price).to_d
      current_val = holding.current_value(market_price)
      allocation = total_value.positive? ? ((current_val / total_value) * 100).round(2) : BigDecimal("0")

      HoldingSnapshot.new(
        holding: holding,
        coin_symbol: holding.coin_symbol,
        quantity: holding.quantity.to_d,
        purchase_price: holding.purchase_price.to_d,
        market_price: market_price,
        total_cost: holding.total_cost,
        current_value: current_val,
        profit_loss: holding.profit_loss(market_price),
        profit_loss_percentage: holding.profit_loss_percentage(market_price),
        allocation_percentage: allocation
      )
    end

    Valuation.new(
      portfolio: @portfolio,
      total_cost: total_cost,
      total_value: total_value,
      profit_loss: profit_loss,
      return_percentage: return_percentage,
      holdings_breakdown: breakdown,
      prices: prices,
      price_source: meta[:source],
      fetched_at: meta[:fetched_at]
    )
  end
end
