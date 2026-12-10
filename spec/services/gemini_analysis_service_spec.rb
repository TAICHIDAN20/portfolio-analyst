require "rails_helper"

RSpec.describe GeminiAnalysisService do
  before do
    stub_request(:get, /api\.coingecko\.com/)
      .to_return(
        status: 200,
        body: {
          bitcoin: { usd: 90_000 },
          ethereum: { usd: 3_500 },
          solana: { usd: 190 },
          "usd-coin": { usd: 1.0 }
        }.to_json
      )
  end

  describe "#call" do
    it "raises EmptyPortfolioError when portfolio has zero holdings" do
      empty_portfolio = create(:portfolio)

      expect {
        described_class.new(empty_portfolio, api_key: "test-gemini-key").call
      }.to raise_error(GeminiAnalysisService::EmptyPortfolioError, /at least one holding/)
    end

    it "calls Gemini API when api_key is present and creates an immutable AiReport" do
      portfolio = create(:portfolio, :with_holdings)
      gemini_payload = {
        candidates: [
          {
            content: {
              parts: [
                {
                  text: "```json\n{\"risk_score\": 64, \"diversification_score\": 78, \"recommendation\": \"Well-diversified BTC and ETH core allocation.\"}\n```"
                }
              ]
            }
          }
        ]
      }

      stub_request(:post, "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent")
        .with(headers: { "x-goog-api-key" => "test-gemini-key" })
        .to_return(status: 200, body: gemini_payload.to_json, headers: { "Content-Type" => "application/json" })

      report = described_class.new(portfolio, api_key: "test-gemini-key", model: "gemini-2.5-flash").call

      expect(report).to be_persisted
      expect(report).to be_readonly
      expect(report.risk_score).to eq(64)
      expect(report.diversification_score).to eq(78)
      expect(report.recommendation).to eq("Well-diversified BTC and ETH core allocation.")
    end

    it "falls back gracefully to quantitative heuristic analysis when Gemini API fails" do
      portfolio = create(:portfolio, :with_holdings)
      stub_request(:post, /generativelanguage\.googleapis\.com/).to_return(status: 503, body: "Unavailable")

      report = described_class.new(portfolio, api_key: "test-gemini-key").call

      expect(report).to be_persisted
      expect(report.risk_score).to be_between(1, 100)
      expect(report.diversification_score).to be_between(1, 100)
      expect(report.recommendation).to include(portfolio.name)
    end

    it "generates tailored heuristic recommendations across altcoin-heavy, stablecoin-heavy, and balanced allocations when api_key is absent" do
      alt_portfolio = create(:portfolio, name: "Altcoin Heavy")
      create(:holding, portfolio: alt_portfolio, coin_symbol: "SOL", quantity: 50, purchase_price: 150)
      create(:holding, portfolio: alt_portfolio, coin_symbol: "ADA", quantity: 8_000, purchase_price: 0.80)
      create(:holding, portfolio: alt_portfolio, coin_symbol: "DOT", quantity: 900, purchase_price: 7.00)

      stable_portfolio = create(:portfolio, name: "Stable Reserve")
      create(:holding, portfolio: stable_portfolio, coin_symbol: "USDC", quantity: 50_000, purchase_price: 1.0)
      create(:holding, portfolio: stable_portfolio, coin_symbol: "BTC", quantity: 0.35, purchase_price: 70_000)

      balanced_portfolio = create(:portfolio, name: "Balanced Multi")
      create(:holding, portfolio: balanced_portfolio, coin_symbol: "BTC", quantity: 0.4, purchase_price: 70_000)
      create(:holding, portfolio: balanced_portfolio, coin_symbol: "ETH", quantity: 10.0, purchase_price: 3_000)
      create(:holding, portfolio: balanced_portfolio, coin_symbol: "USDC", quantity: 25_000, purchase_price: 1.0)

      alt_report = described_class.new(alt_portfolio, api_key: nil).call
      stable_report = described_class.new(stable_portfolio, api_key: nil).call
      balanced_report = described_class.new(balanced_portfolio, api_key: nil).call

      expect(alt_report.recommendation).to include("altcoin")
      expect(stable_report.recommendation).to include("stablecoin")
      expect(balanced_report.recommendation).to include("balanced")
      expect(stable_report.risk_score).to be < alt_report.risk_score
    end
  end
end
