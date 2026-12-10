class AiMessage < ApplicationRecord
  belongs_to :user
  belongs_to :portfolio, optional: true

  enum :sender_role, { user: "user", assistant: "assistant" }, validate: true

  validates :sender_role, presence: true
  validates :content, presence: true, length: { maximum: 4000 }
  validate :portfolio_belongs_to_user

  private

  def portfolio_belongs_to_user
    return if portfolio.nil? || user.nil?
    return if portfolio.user_id == user.id

    errors.add(:portfolio, "must belong to the signed-in user")
  end
end
