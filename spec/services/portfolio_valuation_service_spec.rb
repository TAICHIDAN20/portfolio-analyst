require "rails_helper"

RSpec.describe PortfolioValuationService do
  let(:portfolio) { create(:portfolio, name: "Multi-Asset Fund") }

  before do
    create(:holding, portfolio: portfolio, coin_symbol: "BTC", quantity: 1.0, purchase_price: 60_000.0)
    create(:holding, portfolio: portfolio, coin_symbol: "ETH", quantity: 10.0, purchase_price: 2_000.0)

    stub_request(:get, /api\.coingecko\.com/)
      .to_return(
        status: 200,
        body: { bitcoin: { usd: 80_000 }, ethereum: { usd: 2_000 } }.to_json
      )
  end

  it "calculates portfolio valuation, profit/loss, and holding weights" do
    valuation = described_class.new(portfolio).call

    expect(valuation.total_cost).to eq(BigDecimal("80000.00"))
    expect(valuation.total_value).to eq(BigDecimal("100000.00"))
    expect(valuation.profit_loss).to eq(BigDecimal("20000.00"))
    expect(valuation.return_percentage).to eq(BigDecimal("25.00"))
    expect(valuation.price_source).to eq(:live)

    btc_item = valuation.holdings_breakdown.find { |i| i.coin_symbol == "BTC" }
    eth_item = valuation.holdings_breakdown.find { |i| i.coin_symbol == "ETH" }

    expect(btc_item.allocation_percentage).to eq(BigDecimal("80.00"))
    expect(eth_item.allocation_percentage).to eq(BigDecimal("20.00"))
  end

  it "aggregates multiple portfolios with a single batched price fetch" do
    second_portfolio = create(:portfolio, user: portfolio.user, name: "Empty Portfolio")
    aggregate = described_class.aggregate_for_portfolios([ portfolio, second_portfolio ])

    expect(aggregate[:total_cost]).to eq(BigDecimal("80000.00"))
    expect(aggregate[:total_value]).to eq(BigDecimal("100000.00"))
    expect(aggregate[:profit_loss]).to eq(BigDecimal("20000.00"))
    expect(aggregate[:valuations][second_portfolio].total_value).to eq(BigDecimal("0.00"))
  end
end
