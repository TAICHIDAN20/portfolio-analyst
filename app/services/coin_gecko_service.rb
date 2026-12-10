require "net/http"
require "openssl"
require "json"

class CoinGeckoService
  BASE_URL = "https://api.coingecko.com/api/v3/simple/price".freeze

  COIN_ID_MAP = {
    "BTC" => "bitcoin",
    "ETH" => "ethereum",
    "SOL" => "solana",
    "BNB" => "binancecoin",
    "XRP" => "ripple",
    "ADA" => "cardano",
    "AVAX" => "avalanche-2",
    "DOT" => "polkadot",
    "LINK" => "chainlink",
    "DOGE" => "dogecoin",
    "MATIC" => "matic-network",
    "POL" => "polygon-ecosystem-token",
    "LTC" => "litecoin",
    "UNI" => "uniswap",
    "ATOM" => "cosmos",
    "AAVE" => "aave",
    "NEAR" => "near",
    "USDC" => "usd-coin",
    "USDT" => "tether"
  }.freeze

  FALLBACK_PRICES = {
    "BTC" => BigDecimal("95000.00"),
    "ETH" => BigDecimal("3400.00"),
    "SOL" => BigDecimal("190.00"),
    "BNB" => BigDecimal("650.00"),
    "XRP" => BigDecimal("2.20"),
    "ADA" => BigDecimal("0.95"),
    "AVAX" => BigDecimal("38.00"),
    "DOT" => BigDecimal("7.50"),
    "LINK" => BigDecimal("22.00"),
    "DOGE" => BigDecimal("0.35"),
    "MATIC" => BigDecimal("0.55"),
    "POL" => BigDecimal("0.55"),
    "LTC" => BigDecimal("110.00"),
    "UNI" => BigDecimal("13.50"),
    "ATOM" => BigDecimal("8.20"),
    "AAVE" => BigDecimal("260.00"),
    "NEAR" => BigDecimal("6.40"),
    "USDC" => BigDecimal("1.00"),
    "USDT" => BigDecimal("1.00")
  }.freeze

  def initialize(api_key: ENV["COINGECKO_API_KEY"], force_refresh: false)
    @api_key = api_key
    @force_refresh = force_refresh
  end

  def self.coin_id_for(symbol)
    normalized = symbol.to_s.strip.upcase
    COIN_ID_MAP.fetch(normalized, normalized.downcase)
  end

  def fetch_prices(symbols)
    fetch_prices_with_meta(symbols)[:prices]
  end

  def fetch_prices_with_meta(symbols)
    normalized_symbols = Array(symbols).map { |s| s.to_s.strip.upcase }.reject(&:blank?).uniq.sort
    return { prices: {}, source: :live, fetched_at: Time.current } if normalized_symbols.empty?

    cache_key = "coingecko_prices/v1/#{normalized_symbols.join(',')}"
    Rails.cache.delete(cache_key) if @force_refresh

    Rails.cache.fetch(cache_key, expires_in: 60.seconds) do
      request_live_prices(normalized_symbols)
    end
  rescue StandardError => e
    Rails.logger.warn("[CoinGeckoService] Falling back to reference prices: #{e.class} - #{e.message}")
    build_fallback_response(normalized_symbols)
  end

  private

  def request_live_prices(normalized_symbols)
    symbol_to_id = normalized_symbols.index_with { |sym| self.class.coin_id_for(sym) }
    uri = URI(BASE_URL)
    uri.query = URI.encode_www_form(
      ids: symbol_to_id.values.uniq.join(","),
      vs_currencies: "usd"
    )

    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = true
    http.verify_mode = OpenSSL::SSL::VERIFY_PEER
    http.cert_store = OpenSSL::X509::Store.new.tap(&:set_default_paths)
    http.open_timeout = 5
    http.read_timeout = 5

    request = Net::HTTP::Get.new(uri)
    request["Accept"] = "application/json"
    request["User-Agent"] = "PortfolioAnalyst/1.0 (Ruby on Rails)"
    request["x-cg-demo-api-key"] = @api_key if @api_key.present?

    response = http.request(request)
    raise "CoinGecko HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)

    payload = JSON.parse(response.body)
    prices = {}

    symbol_to_id.each do |sym, coin_id|
      usd_value = payload.dig(coin_id, "usd")
      if usd_value.present?
        prices[sym] = BigDecimal(usd_value.to_s)
      elsif FALLBACK_PRICES.key?(sym)
        prices[sym] = FALLBACK_PRICES[sym]
      end
    end

    { prices: prices, source: :live, fetched_at: Time.current }
  end

  def build_fallback_response(normalized_symbols)
    prices = normalized_symbols.each_with_object({}) do |sym, acc|
      acc[sym] = FALLBACK_PRICES[sym] if FALLBACK_PRICES.key?(sym)
    end
    { prices: prices, source: :fallback, fetched_at: Time.current }
  end
end
