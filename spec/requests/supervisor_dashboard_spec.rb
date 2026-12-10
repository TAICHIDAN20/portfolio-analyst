require "rails_helper"

RSpec.describe "Supervisor Oversight Portal & Read-Only Enforcement", type: :request do
  let!(:org_alpha) { create(:organization, name: "Alpha Quant Club") }
  let!(:org_beta) { create(:organization, name: "Harbour Peak Ventures") }

  let!(:alpha_supervisor) { create(:user, :supervisor, email: "supervisor@alpha.org", organization: org_alpha) }
  let!(:alpha_investor) { create(:user, :investor, email: "alice@alpha.org", organization: org_alpha) }
  let!(:beta_investor) { create(:user, :investor, email: "charlie@harbour.org", organization: org_beta) }

  let!(:alpha_portfolio) { create(:portfolio, user: alpha_investor, name: "Alice Layer-1 Portfolio") }
  let!(:alpha_holding) { create(:holding, portfolio: alpha_portfolio, coin_symbol: "BTC", quantity: 1.5, purchase_price: 60_000) }
  let!(:alpha_report) { create(:ai_report, portfolio: alpha_portfolio, risk_score: 72, diversification_score: 68, recommendation: "Monitor BTC concentration.") }

  let!(:beta_portfolio) { create(:portfolio, user: beta_investor, name: "Charlie Rival Portfolio") }

  before do
    create(:holding, portfolio: beta_portfolio, coin_symbol: "ETH", quantity: 20.0, purchase_price: 3_000)
    stub_request(:get, /api\.coingecko\.com/)
      .to_return(status: 200, body: { bitcoin: { usd: 90_000 }, ethereum: { usd: 3_500 } }.to_json)
  end

  describe "role protection: investors cannot inspect other members" do
    it "blocks investors from accessing the supervisor dashboard, member view, or portfolio view" do
      sign_in alpha_investor

      get supervisor_dashboard_path
      expect(response).to redirect_to(portfolios_path)
      expect(flash[:alert]).to include("Only Club Supervisors")

      get supervisor_member_path(alpha_investor)
      expect(response).to redirect_to(portfolios_path)

      get supervisor_portfolio_path(alpha_portfolio)
      expect(response).to redirect_to(portfolios_path)
    end
  end

  describe "supervisor read-only inspection & cross-organization isolation" do
    before { sign_in alpha_supervisor }

    it "redirects root_path to supervisor_dashboard_path for supervisors" do
      get root_path
      expect(response).to redirect_to(supervisor_dashboard_path)
    end

    it "allows supervisor to view own club members' performances, portfolios, holdings, and AI risk details" do
      get supervisor_dashboard_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Alpha Quant Club", "alice@alpha.org", "$135,000.00", "72/100")
      expect(response.body).not_to include("charlie@harbour.org", "Harbour Peak Ventures")

      get supervisor_dashboard_path, params: { query: "alice" }
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("alice@alpha.org")

      get supervisor_member_path(alpha_investor)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Alice Layer-1 Portfolio", "Read-Only Member Inspection")

      get supervisor_portfolio_path(alpha_portfolio)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Alice Layer-1 Portfolio", "BTC", "Monitor BTC concentration.", "No Edits Permitted")
    end

    it "blocks supervisor from viewing members or portfolios belonging to another organization" do
      get supervisor_member_path(beta_investor)
      expect(response).to redirect_to(supervisor_dashboard_path)
      expect(flash[:alert]).to include("not found in your organization")

      get supervisor_portfolio_path(beta_portfolio)
      expect(response).to redirect_to(supervisor_dashboard_path)
      expect(flash[:alert]).to include("not found in your organization")
    end

    it "strictly blocks supervisor from creating, updating, or deleting any portfolio, holding, AI report, or AI message" do
      expect {
        post portfolios_path, params: { portfolio: { name: "Supervisor Write Attempt" } }
      }.not_to change(Portfolio, :count)
      expect(response).to redirect_to(supervisor_dashboard_path)
      expect(flash[:alert]).to include("Read-only access")

      patch portfolio_path(alpha_portfolio), params: { portfolio: { name: "Tampered Name" } }
      expect(response).to redirect_to(supervisor_dashboard_path)
      expect(alpha_portfolio.reload.name).to eq("Alice Layer-1 Portfolio")

      expect {
        delete portfolio_path(alpha_portfolio)
      }.not_to change(Portfolio, :count)

      expect {
        post portfolio_holdings_path(alpha_portfolio), params: {
          holding: { coin_symbol: "SOL", quantity: 10, purchase_price: 150 }
        }
      }.not_to change(Holding, :count)

      expect {
        delete portfolio_holding_path(alpha_portfolio, alpha_holding)
      }.not_to change(Holding, :count)

      expect {
        post portfolio_ai_reports_path(alpha_portfolio)
      }.not_to change(AiReport, :count)

      expect {
        post ai_messages_path, params: { ai_message: { content: "Can supervisor chat?" } }
      }.not_to change(AiMessage, :count)
      expect(response).to redirect_to(supervisor_dashboard_path)
    end
  end
end
