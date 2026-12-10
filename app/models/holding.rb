class Holding < ApplicationRecord
  POPULAR_COINS = [
    %w[BTC Bitcoin],
    %w[ETH Ethereum],
    %w[SOL Solana],
    %w[BNB BNB],
    %w[XRP XRP],
    %w[ADA Cardano],
    %w[AVAX Avalanche],
    %w[DOT Polkadot],
    %w[LINK Chainlink],
    %w[DOGE Dogecoin],
    %w[LTC Litecoin],
    %w[UNI Uniswap],
    %w[ATOM Cosmos],
    %w[USDC USD\ Coin],
    %w[USDT Tether]
  ].freeze

  belongs_to :portfolio

  before_validation :normalize_coin_symbol

  validates :coin_symbol, presence: true,
                          format: {
                            with: /\A[A-Z0-9]{2,10}\z/,
                            message: "must be 2-10 uppercase letters or numbers (e.g., BTC, ETH)"
                          }
  validates :quantity, presence: true, numericality: { greater_than: 0 }
  validates :purchase_price, presence: true, numericality: { greater_than: 0 }

  def total_cost
    (quantity.to_d * purchase_price.to_d).round(2)
  end

  def current_value(market_price = nil)
    effective_price = (market_price || purchase_price).to_d
    (quantity.to_d * effective_price).round(2)
  end

  def profit_loss(market_price = nil)
    (current_value(market_price) - total_cost).round(2)
  end

  def profit_loss_percentage(market_price = nil)
    cost = total_cost
    return BigDecimal("0") unless cost.positive?

    ((profit_loss(market_price) / cost) * 100).round(2)
  end

  private

  def normalize_coin_symbol
    self.coin_symbol = coin_symbol.to_s.strip.upcase if coin_symbol.present?
  end
end
