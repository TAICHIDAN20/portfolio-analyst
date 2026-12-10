require "rails_helper"

RSpec.describe "Admin Dashboard", type: :request do
  let!(:org_alpha) { create(:organization, name: "Alpha Quant Club") }
  let!(:org_beta) { create(:organization, name: "Beta Rival Club") }

  let!(:alpha_admin) { create(:user, :admin, email: "admin@alpha.org", organization: org_alpha) }
  let!(:alpha_investor) { create(:user, :investor, email: "alice@alpha.org", organization: org_alpha) }

  let!(:beta_admin) { create(:user, :admin, email: "admin@beta.org", organization: org_beta) }
  let!(:beta_investor) { create(:user, :investor, email: "bob@beta.org", organization: org_beta) }

  before do
    alpha_portfolio = create(:portfolio, user: alpha_investor, name: "Alpha Fund")
    create(:holding, portfolio: alpha_portfolio, coin_symbol: "BTC", quantity: 2.0, purchase_price: 50_000)
    create(:ai_report, portfolio: alpha_portfolio, risk_score: 60, diversification_score: 75)

    beta_portfolio = create(:portfolio, user: beta_investor, name: "Beta Secret Fund")
    create(:holding, portfolio: beta_portfolio, coin_symbol: "ETH", quantity: 100.0, purchase_price: 3_000)

    stub_request(:get, /api\.coingecko\.com/)
      .to_return(status: 200, body: { bitcoin: { usd: 90_000 }, ethereum: { usd: 3_500 } }.to_json)
  end

  it "blocks unauthenticated users" do
    get admin_dashboard_path
    expect(response).to redirect_to(new_user_session_path)
  end

  it "blocks investor role users from accessing the admin dashboard" do
    sign_in alpha_investor
    get admin_dashboard_path
    expect(response).to redirect_to(portfolios_path)
    expect(flash[:alert]).to include("Only organization admins")
  end

  it "displays only the admin's own organization users and aggregate portfolio statistics" do
    sign_in alpha_admin
    get admin_dashboard_path

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Alpha Quant Club")
    expect(response.body).to include("admin@alpha.org", "alice@alpha.org")
    expect(response.body).to include("$180,000.00") # 2 BTC * $90,000

    # Strict cross-tenant isolation: never leaks Beta Rival Club members or ETH exposure
    expect(response.body).not_to include("Beta Rival Club")
    expect(response.body).not_to include("admin@beta.org", "bob@beta.org")
    expect(response.body).not_to include("$350,000.00")
  end

  it "supports filtering organization members by role and email query" do
    sign_in alpha_admin

    get admin_dashboard_path, params: { role: "investor", query: "alice" }
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("alice@alpha.org")
    expect(response.body).not_to include("<td class=\"ps-4 fw-semibold\">admin@alpha.org</td>")
  end
end
