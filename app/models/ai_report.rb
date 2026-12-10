class AiReport < ApplicationRecord
  belongs_to :portfolio

  before_destroy :prevent_destruction

  validates :risk_score, presence: true,
                         numericality: {
                           only_integer: true,
                           greater_than_or_equal_to: 1,
                           less_than_or_equal_to: 100
                         }
  validates :diversification_score, presence: true,
                                    numericality: {
                                      only_integer: true,
                                      greater_than_or_equal_to: 1,
                                      less_than_or_equal_to: 100
                                    }
  validates :recommendation, presence: true
  validate :portfolio_must_have_holdings, on: :create

  def readonly?
    persisted?
  end

  def risk_level
    return "High" if risk_score.to_i >= 70
    return "Moderate" if risk_score.to_i >= 40

    "Low"
  end

  def diversification_level
    return "Strong" if diversification_score.to_i >= 70
    return "Moderate" if diversification_score.to_i >= 40

    "Concentrated"
  end

  private

  def portfolio_must_have_holdings
    return if portfolio.present? && portfolio.ready_for_analysis?

    errors.add(:portfolio, "must have at least one holding before generating an AI report")
  end

  def prevent_destruction
    raise ActiveRecord::ReadOnlyRecord, "AI reports are immutable after generation"
  end
end
