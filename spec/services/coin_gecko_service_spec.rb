require "rails_helper"

RSpec.describe CoinGeckoService do
  subject(:service) { described_class.new(api_key: "test-cg-key") }

  describe "#fetch_prices_with_meta" do
    it "returns empty hash without making HTTP calls when symbols list is empty" do
      result = service.fetch_prices_with_meta([])
      expect(result[:prices]).to eq({})
      expect(result[:source]).to eq(:live)
    end

    it "fetches live USD prices from CoinGecko API and maps back to symbols" do
      stub_request(:get, CoinGeckoService::BASE_URL)
        .with(
          query: { ids: "bitcoin,ethereum", vs_currencies: "usd" },
          headers: { "x-cg-demo-api-key" => "test-cg-key" }
        )
        .to_return(
          status: 200,
          body: { bitcoin: { usd: 98_500.25 }, ethereum: { usd: 3_720.50 } }.to_json,
          headers: { "Content-Type" => "application/json" }
        )

      prices = service.fetch_prices(%w[btc ETH])
      expect(prices["BTC"]).to eq(BigDecimal("98500.25"))
      expect(prices["ETH"]).to eq(BigDecimal("3720.5"))
    end

    it "falls back gracefully to reference prices when CoinGecko API returns HTTP 429 or fails" do
      stub_request(:get, /api\.coingecko\.com/).to_return(status: 429, body: "Rate limit exceeded")

      result = service.fetch_prices_with_meta(%w[BTC SOL UNKNOWNCOIN])
      expect(result[:source]).to eq(:fallback)
      expect(result[:prices]["BTC"]).to eq(CoinGeckoService::FALLBACK_PRICES["BTC"])
      expect(result[:prices]["SOL"]).to eq(CoinGeckoService::FALLBACK_PRICES["SOL"])
      expect(result[:prices]).not_to have_key("UNKNOWNCOIN")
    end

    it "uses fallback price for known coin missing from API payload" do
      stub_request(:get, /api\.coingecko\.com/)
        .to_return(status: 200, body: { bitcoin: { usd: 99_000 } }.to_json)

      result = service.fetch_prices_with_meta(%w[BTC ETH])
      expect(result[:source]).to eq(:live)
      expect(result[:prices]["BTC"]).to eq(BigDecimal("99000"))
      expect(result[:prices]["ETH"]).to eq(CoinGeckoService::FALLBACK_PRICES["ETH"])
    end
  end
end
