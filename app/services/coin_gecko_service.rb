require "net/http"
require "openssl"
require "json"

class CoinGeckoService
  BASE_URL = "https://api.coingecko.com/api/v3/simple/price".freeze
  COINBASE_RATES_URL = "https://api.coinbase.com/v2/exchange-rates?currency=USD".freeze
  BINANCE_VISION_URL = "https://data-api.binance.vision/api/v3/ticker/price".freeze

  FRESH_TTL = 60.seconds
  LAST_KNOWN_TTL = 24.hours
  REFRESH_COOLDOWN = 10.seconds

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

  STABLE_PARITY = %w[USDC USDT].freeze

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

    cached_prices, missing_symbols, latest_ts = read_fresh_per_coin_cache(normalized_symbols)

    if !@force_refresh && missing_symbols.empty?
      return { prices: cached_prices, source: :live, fetched_at: latest_ts || Time.current }
    end

    symbols_to_fetch = @force_refresh ? normalized_symbols : missing_symbols
    live_prices = fetch_from_live_providers(symbols_to_fetch)

    if live_prices.any?
      now = Time.current
      persist_per_coin_cache(live_prices, now)
      merged = cached_prices.merge(live_prices)
      fill_remaining_with_last_known_or_fallback!(merged, normalized_symbols)
      { prices: merged, source: :live, fetched_at: now }
    else
      build_resilient_fallback(normalized_symbols, cached_prices)
    end
  end

  private

  def read_fresh_per_coin_cache(symbols)
    found = {}
    missing = []
    latest_ts = nil

    symbols.each do |sym|
      entry = Rails.cache.read(fresh_cache_key(sym))
      if entry.is_a?(Hash) && entry[:price].present?
        found[sym] = entry[:price]
        latest_ts = [ latest_ts, entry[:fetched_at] ].compact.max
      else
        missing << sym
      end
    end

    [ found, missing, latest_ts ]
  end

  def persist_per_coin_cache(prices_hash, timestamp)
    prices_hash.each do |sym, price|
      payload = { price: price, fetched_at: timestamp }
      Rails.cache.write(fresh_cache_key(sym), payload, expires_in: FRESH_TTL)
      Rails.cache.write(last_known_cache_key(sym), payload, expires_in: LAST_KNOWN_TTL)
    end
  end

  def fetch_from_live_providers(symbols)
    coingecko_prices = try_coingecko(symbols)
    return coingecko_prices unless coingecko_prices.nil?

    try_secondary_spot_feeds(symbols)
  end

  def try_coingecko(symbols)
    symbol_to_id = symbols.index_with { |sym| self.class.coin_id_for(sym) }
    uri = URI(BASE_URL)
    uri.query = URI.encode_www_form(
      ids: symbol_to_id.values.uniq.join(","),
      vs_currencies: "usd"
    )

    headers = { "Accept" => "application/json", "User-Agent" => "PortfolioAnalyst/1.0" }
    headers["x-cg-demo-api-key"] = @api_key if @api_key.present?

    payload = perform_json_get(uri, headers: headers)
    prices = {}
    symbol_to_id.each do |sym, coin_id|
      usd_value = payload.dig(coin_id, "usd")
      prices[sym] = BigDecimal(usd_value.to_s) if usd_value.present?
    end
    prices
  rescue StandardError => e
    Rails.logger.warn("[CoinGeckoService] Primary CoinGecko feed unavailable (#{e.class}: #{e.message}); trying secondary live feed.")
    nil
  end

  def try_secondary_spot_feeds(symbols)
    prices = try_coinbase_rates(symbols)
    still_missing = symbols - prices.keys
    if still_missing.any?
      prices.merge!(try_binance_vision(still_missing))
    end
    prices
  end

  def try_coinbase_rates(symbols)
    payload = perform_json_get(URI(COINBASE_RATES_URL))
    rates = payload.dig("data", "rates") || {}
    prices = {}

    symbols.each do |sym|
      if STABLE_PARITY.include?(sym)
        prices[sym] = BigDecimal("1.00")
        next
      end

      raw_rate = rates[sym]
      next if raw_rate.blank?

      rate = BigDecimal(raw_rate.to_s)
      next unless rate.positive?

      prices[sym] = (BigDecimal("1.0") / rate).round(6)
    end
    prices
  rescue StandardError => e
    Rails.logger.warn("[CoinGeckoService] Secondary Coinbase feed unavailable (#{e.class}: #{e.message}).")
    {}
  end

  def try_binance_vision(symbols)
    prices = {}
    symbols.each do |sym|
      if STABLE_PARITY.include?(sym)
        prices[sym] = BigDecimal("1.00")
        next
      end

      uri = URI(BINANCE_VISION_URL)
      uri.query = URI.encode_www_form(symbol: "#{sym}USDT")
      payload = perform_json_get(uri)
      raw_price = payload["price"]
      prices[sym] = BigDecimal(raw_price.to_s) if raw_price.present?
    end
    prices
  rescue StandardError => e
    Rails.logger.warn("[CoinGeckoService] Secondary Binance Vision feed unavailable (#{e.class}: #{e.message}).")
    prices
  end

  def fill_remaining_with_last_known_or_fallback!(prices_hash, symbols)
    symbols.each do |sym|
      next if prices_hash.key?(sym)

      last_known = Rails.cache.read(last_known_cache_key(sym))
      if last_known.is_a?(Hash) && last_known[:price].present?
        prices_hash[sym] = last_known[:price]
      elsif FALLBACK_PRICES.key?(sym)
        prices_hash[sym] = FALLBACK_PRICES[sym]
      end
    end
  end

  def build_resilient_fallback(symbols, already_cached)
    prices = already_cached.dup
    any_last_known = already_cached.any?
    latest_ts = nil

    symbols.each do |sym|
      next if prices.key?(sym)

      last_known = Rails.cache.read(last_known_cache_key(sym))
      if last_known.is_a?(Hash) && last_known[:price].present?
        prices[sym] = last_known[:price]
        latest_ts = [ latest_ts, last_known[:fetched_at] ].compact.max
        any_last_known = true
      elsif FALLBACK_PRICES.key?(sym)
        prices[sym] = FALLBACK_PRICES[sym]
      end
    end

    source = any_last_known ? :live : :fallback
    { prices: prices, source: source, fetched_at: latest_ts || Time.current }
  end

  def perform_json_get(uri, headers: { "Accept" => "application/json", "User-Agent" => "PortfolioAnalyst/1.0" })
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = (uri.scheme == "https")
    if http.use_ssl?
      http.verify_mode = OpenSSL::SSL::VERIFY_PEER
      http.cert_store = OpenSSL::X509::Store.new.tap(&:set_default_paths)
    end
    http.open_timeout = 4
    http.read_timeout = 4

    request = Net::HTTP::Get.new(uri)
    headers.each { |k, v| request[k] = v }

    response = http.request(request)
    raise "HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)

    JSON.parse(response.body)
  end

  def fresh_cache_key(sym)
    "coingecko_price/v2/fresh/#{sym}"
  end

  def last_known_cache_key(sym)
    "coingecko_price/v2/last_known/#{sym}"
  end
end
