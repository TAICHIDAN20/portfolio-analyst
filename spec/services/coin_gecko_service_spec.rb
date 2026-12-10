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

    it "automatically switches to Coinbase/Binance real-time spot feeds when CoinGecko rate-limits (HTTP 429)" do
      stub_request(:get, /api\.coingecko\.com/).to_return(status: 429, body: "Too Many Requests")
      stub_request(:get, CoinGeckoService::COINBASE_RATES_URL)
        .to_return(
          status: 200,
          body: {
            data: {
              currency: "USD",
              rates: {
                "BTC" => "0.00001",   # $100,000.00
                "ETH" => "0.00025"    # $4,000.00
              }
            }
          }.to_json
        )
      stub_request(:get, /data-api\.binance\.vision/)
        .with(query: { symbol: "BNBUSDT" })
        .to_return(status: 200, body: { symbol: "BNBUSDT", price: "715.50" }.to_json)

      result = service.fetch_prices_with_meta(%w[BTC ETH BNB USDC])
      expect(result[:source]).to eq(:live)
      expect(result[:prices]["BTC"]).to eq(BigDecimal("100000.0"))
      expect(result[:prices]["ETH"]).to eq(BigDecimal("4000.0"))
      expect(result[:prices]["BNB"]).to eq(BigDecimal("715.5"))
      expect(result[:prices]["USDC"]).to eq(BigDecimal("1.00"))
    end

    it "preserves last-known-good live prices on force_refresh instead of reverting to $95,000 if all feeds fail" do
      memory_cache = ActiveSupport::Cache::MemoryStore.new
      allow(Rails).to receive(:cache).and_return(memory_cache)

      stub_request(:get, /api\.coingecko\.com/)
        .to_return(
          { status: 200, body: { bitcoin: { usd: 102_450.00 } }.to_json },
          { status: 429, body: "Rate limit" }
        )
      stub_request(:get, /api\.coinbase\.com/).to_return(status: 503)
      stub_request(:get, /data-api\.binance\.vision/).to_return(status: 503)

      # First fetch succeeds and caches $102,450
      first = described_class.new.fetch_prices_with_meta([ "BTC" ])
      expect(first[:prices]["BTC"]).to eq(BigDecimal("102450.0"))

      # Second fetch with force_refresh hits 429/503 everywhere, but keeps $102,450 instead of $95,000
      refreshed = described_class.new(force_refresh: true).fetch_prices_with_meta([ "BTC" ])
      expect(refreshed[:source]).to eq(:live)
      expect(refreshed[:prices]["BTC"]).to eq(BigDecimal("102450.0"))
    end

    it "falls back to reference prices only when completely offline with no prior live cache" do
      stub_request(:get, /api\.coingecko\.com/).to_return(status: 429, body: "Rate limit exceeded")
      stub_request(:get, /api\.coinbase\.com/).to_return(status: 503)
      stub_request(:get, /data-api\.binance\.vision/).to_return(status: 503)

      result = service.fetch_prices_with_meta(%w[BTC SOL UNKNOWNCOIN])
      expect(result[:source]).to eq(:fallback)
      expect(result[:prices]["BTC"]).to eq(CoinGeckoService::FALLBACK_PRICES["BTC"])
      expect(result[:prices]["SOL"]).to eq(CoinGeckoService::FALLBACK_PRICES["SOL"])
      expect(result[:prices]).not_to have_key("UNKNOWNCOIN")
    end

    it "uses fallback price for known coin missing from CoinGecko 200 payload" do
      stub_request(:get, /api\.coingecko\.com/)
        .to_return(status: 200, body: { bitcoin: { usd: 99_000 } }.to_json)

      result = service.fetch_prices_with_meta(%w[BTC ETH])
      expect(result[:source]).to eq(:live)
      expect(result[:prices]["BTC"]).to eq(BigDecimal("99000"))
      expect(result[:prices]["ETH"]).to eq(CoinGeckoService::FALLBACK_PRICES["ETH"])
    end
  end
end
