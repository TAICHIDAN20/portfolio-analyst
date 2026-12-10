require "rails_helper"

RSpec.describe "Portfolios", type: :request do
  let(:org_a) { create(:organization, name: "Club A") }
  let(:org_b) { create(:organization, name: "Club B") }
  let(:investor) { create(:user, organization: org_a) }
  let(:peer_in_same_org) { create(:user, organization: org_a) }
  let(:outsider_in_other_org) { create(:user, organization: org_b) }

  before do
    stub_request(:get, /api\.coingecko\.com/)
      .to_return(status: 200, body: { bitcoin: { usd: 92_000 }, ethereum: { usd: 3_400 } }.to_json)
  end

  describe "authentication guard" do
    it "redirects unauthenticated requests to sign in" do
      get portfolios_path
      expect(response).to redirect_to(new_user_session_path)
    end
  end

  describe "CRUD and search/filter for authenticated owner" do
    before { sign_in investor }

    it "lists only the current user's portfolios and supports query & coin filtering" do
      own_btc = create(:portfolio, user: investor, name: "My BTC Vault")
      create(:holding, portfolio: own_btc, coin_symbol: "BTC", quantity: 1.0, purchase_price: 60_000)
      own_eth = create(:portfolio, user: investor, name: "My ETH Staking")
      create(:holding, portfolio: own_eth, coin_symbol: "ETH", quantity: 5.0, purchase_price: 2_500)
      peer_portfolio = create(:portfolio, user: peer_in_same_org, name: "Peer Secret Fund")
      other_org_portfolio = create(:portfolio, user: outsider_in_other_org, name: "Other Org Fund")

      get portfolios_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("My BTC Vault", "My ETH Staking")
      expect(response.body).not_to include(peer_portfolio.name, other_org_portfolio.name)

      get portfolios_path, params: { query: "Vault" }
      expect(response.body).to include("My BTC Vault")
      expect(response.body).not_to include("My ETH Staking")

      get portfolios_path, params: { coin_symbol: "ETH" }
      expect(response.body).to include("My ETH Staking")
      expect(response.body).not_to include("My BTC Vault")
    end

    it "renders new and creates a portfolio with valid attributes" do
      get new_portfolio_path
      expect(response).to have_http_status(:ok)

      expect {
        post portfolios_path, params: { portfolio: { name: "Macro Digital Fund" } }
      }.to change(investor.portfolios, :count).by(1)

      portfolio = investor.portfolios.reload.last
      expect(response).to redirect_to(portfolio_path(portfolio))
    end

    it "re-renders new with 422 on invalid portfolio creation" do
      post portfolios_path, params: { portfolio: { name: "" } }
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "updates and deletes own portfolio" do
      portfolio = create(:portfolio, user: investor, name: "Initial Name")

      get edit_portfolio_path(portfolio)
      expect(response).to have_http_status(:ok)

      patch portfolio_path(portfolio), params: { portfolio: { name: "Updated Name" } }
      expect(response).to redirect_to(portfolio_path(portfolio))
      expect(portfolio.reload.name).to eq("Updated Name")

      patch portfolio_path(portfolio), params: { portfolio: { name: "" } }
      expect(response).to have_http_status(:unprocessable_content)

      expect {
        delete portfolio_path(portfolio)
      }.to change(Portfolio, :count).by(-1)
      expect(response).to redirect_to(portfolios_path)
    end

    it "handles missing portfolio IDs gracefully" do
      get portfolio_path(id: 999_999)
      expect(response).to redirect_to(portfolios_path)
      expect(flash[:alert]).to eq("Portfolio not found.")
    end
  end

  describe "portfolio ownership isolation (same org, admin, and cross-org)" do
    let!(:peer_portfolio) { create(:portfolio, user: peer_in_same_org, name: "Peer Private Portfolio") }
    let!(:other_org_portfolio) { create(:portfolio, user: outsider_in_other_org, name: "Cross-Org Portfolio") }

    it "blocks another investor in the same organization from viewing, editing, or deleting the portfolio" do
      sign_in investor

      get portfolio_path(peer_portfolio)
      expect(response).to redirect_to(portfolios_path)
      expect(flash[:alert]).to include("Access denied")

      patch portfolio_path(peer_portfolio), params: { portfolio: { name: "Hacked" } }
      expect(response).to redirect_to(portfolios_path)
      expect(peer_portfolio.reload.name).to eq("Peer Private Portfolio")

      expect {
        delete portfolio_path(peer_portfolio)
      }.not_to change(Portfolio, :count)
    end

    it "blocks an admin from accessing individual user portfolios" do
      admin = create(:user, :admin, organization: org_a)
      sign_in admin

      get portfolio_path(peer_portfolio)
      expect(response).to redirect_to(portfolios_path)
      expect(flash[:alert]).to include("Access denied")

      get portfolio_path(other_org_portfolio)
      expect(response).to redirect_to(portfolios_path)
    end
  end
end
