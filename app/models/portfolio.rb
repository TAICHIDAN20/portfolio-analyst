class Portfolio < ApplicationRecord
  belongs_to :user
  delegate :organization, to: :user

  has_many :holdings, dependent: :destroy
  has_many :ai_reports, dependent: :delete_all
  has_many :ai_messages, dependent: :destroy

  validates :name, presence: true,
                   length: { maximum: 100 },
                   uniqueness: { scope: :user_id, case_sensitive: false }

  scope :search_by_query, ->(query) {
    return all if query.blank?

    pattern = "%#{sanitize_sql_like(query.strip.downcase)}%"
    holding_portfolio_ids = Holding.where("LOWER(coin_symbol) LIKE ?", pattern).select(:portfolio_id)
    where("LOWER(portfolios.name) LIKE :q OR portfolios.id IN (:ids)", q: pattern, ids: holding_portfolio_ids)
  }

  scope :filter_by_coin, ->(coin_symbol) {
    return all if coin_symbol.blank?

    holding_portfolio_ids = Holding.where(coin_symbol: coin_symbol.strip.upcase).select(:portfolio_id)
    where(id: holding_portfolio_ids)
  }

  def ready_for_analysis?
    holdings.exists? || holdings.any?
  end

  def coin_symbols
    holdings.map(&:coin_symbol).uniq
  end

  def total_cost
    holdings.sum(&:total_cost).to_d.round(2)
  end

  def total_market_value(prices = {})
    holdings.sum { |holding| holding.current_value(prices[holding.coin_symbol]) }.to_d.round(2)
  end

  def total_profit_loss(prices = {})
    (total_market_value(prices) - total_cost).round(2)
  end

  def total_return_percentage(prices = {})
    cost = total_cost
    return BigDecimal("0") unless cost.positive?

    ((total_profit_loss(prices) / cost) * 100).round(2)
  end

  def latest_ai_report
    ai_reports.order(created_at: :desc, id: :desc).first
  end
end
