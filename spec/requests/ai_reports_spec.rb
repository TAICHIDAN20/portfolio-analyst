require "rails_helper"

RSpec.describe "AI Reports", type: :request do
  let(:user) { create(:user) }
  let(:other_user) { create(:user, organization: user.organization) }

  before do
    sign_in user
    stub_request(:get, /api\.coingecko\.com/)
      .to_return(status: 200, body: { bitcoin: { usd: 93_000 }, ethereum: { usd: 3_500 } }.to_json)
  end

  it "blocks AI analysis when portfolio has zero holdings" do
    empty_portfolio = create(:portfolio, user: user)

    expect {
      post portfolio_ai_reports_path(empty_portfolio)
    }.not_to change(AiReport, :count)

    expect(response).to redirect_to(portfolio_path(empty_portfolio))
    expect(flash[:alert]).to include("requires at least one holding")
  end

  it "generates and shows an immutable AI report when portfolio has holdings" do
    portfolio = create(:portfolio, :with_holdings, user: user)

    expect {
      post portfolio_ai_reports_path(portfolio)
    }.to change(portfolio.ai_reports, :count).by(1)

    report = portfolio.ai_reports.last
    expect(response).to redirect_to(portfolio_ai_report_path(portfolio, report))

    get portfolio_ai_report_path(portfolio, report)
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Immutable Record")
    expect(response.body).to include(report.recommendation)
  end

  it "rejects HTTP update and destroy requests on AI reports to enforce immutability" do
    portfolio = create(:portfolio, :with_holdings, user: user)
    report = create(:ai_report, portfolio: portfolio, recommendation: "Locked audit recommendation")

    patch portfolio_ai_report_path(portfolio, report), params: {
      ai_report: { recommendation: "Tampered" }
    }
    expect(response).to redirect_to(portfolio_path(portfolio))
    expect(flash[:alert]).to include("immutable")
    expect(report.reload.recommendation).to eq("Locked audit recommendation")

    expect {
      delete portfolio_ai_report_path(portfolio, report)
    }.not_to change(AiReport, :count)
    expect(response).to redirect_to(portfolio_path(portfolio))
    expect(flash[:alert]).to include("immutable")
  end

  it "handles missing AI report IDs and blocks cross-user AI report access" do
    portfolio = create(:portfolio, :with_holdings, user: user)
    get portfolio_ai_report_path(portfolio, id: 999_999)
    expect(response).to redirect_to(portfolio_path(portfolio))
    expect(flash[:alert]).to eq("AI report not found.")

    other_portfolio = create(:portfolio, :with_holdings, user: other_user)
    other_report = create(:ai_report, portfolio: other_portfolio)
    get portfolio_ai_report_path(other_portfolio, other_report)
    expect(response).to redirect_to(portfolios_path)
    expect(flash[:alert]).to include("Access denied")
  end
end
