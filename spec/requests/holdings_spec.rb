require "rails_helper"

RSpec.describe "Holdings", type: :request do
  let(:user) { create(:user) }
  let(:other_user) { create(:user, organization: user.organization) }
  let(:portfolio) { create(:portfolio, user: user) }
  let(:other_portfolio) { create(:portfolio, user: other_user) }

  before do
    sign_in user
    stub_request(:get, /api\.coingecko\.com/)
      .to_return(status: 200, body: { bitcoin: { usd: 94_000 }, solana: { usd: 195 } }.to_json)
  end

  it "adds, edits, and deletes holdings inside the user's own portfolio" do
    get new_portfolio_holding_path(portfolio)
    expect(response).to have_http_status(:ok)

    expect {
      post portfolio_holdings_path(portfolio), params: {
        holding: { coin_symbol: "btc", quantity: "1.25", purchase_price: "64000" }
      }
    }.to change(portfolio.holdings, :count).by(1)

    holding = portfolio.holdings.last
    expect(holding.coin_symbol).to eq("BTC")
    expect(response).to redirect_to(portfolio_path(portfolio))

    get edit_portfolio_holding_path(portfolio, holding)
    expect(response).to have_http_status(:ok)

    patch portfolio_holding_path(portfolio, holding), params: {
      holding: { quantity: "2.00", purchase_price: "66000" }
    }
    expect(response).to redirect_to(portfolio_path(portfolio))
    expect(holding.reload.quantity).to eq(BigDecimal("2.0"))

    expect {
      delete portfolio_holding_path(portfolio, holding)
    }.to change(portfolio.holdings, :count).by(-1)
    expect(response).to redirect_to(portfolio_path(portfolio))
  end

  it "rejects invalid holding inputs with 422 Unprocessable Content" do
    post portfolio_holdings_path(portfolio), params: {
      holding: { coin_symbol: "BTC", quantity: "-5", purchase_price: "0" }
    }
    expect(response).to have_http_status(:unprocessable_content)

    holding = create(:holding, portfolio: portfolio)
    patch portfolio_holding_path(portfolio, holding), params: {
      holding: { quantity: "0" }
    }
    expect(response).to have_http_status(:unprocessable_content)
  end

  it "handles non-existent holding ID cleanly" do
    get edit_portfolio_holding_path(portfolio, id: 999_999)
    expect(response).to redirect_to(portfolio_path(portfolio))
    expect(flash[:alert]).to eq("Holding not found.")
  end

  it "prevents adding or modifying holdings on another user's portfolio" do
    other_holding = create(:holding, portfolio: other_portfolio, coin_symbol: "SOL")

    expect {
      post portfolio_holdings_path(other_portfolio), params: {
        holding: { coin_symbol: "BTC", quantity: "1.0", purchase_price: "50000" }
      }
    }.not_to change(Holding, :count)
    expect(response).to redirect_to(portfolios_path)

    expect {
      delete portfolio_holding_path(other_portfolio, other_holding)
    }.not_to change(Holding, :count)
    expect(response).to redirect_to(portfolios_path)
  end
end
