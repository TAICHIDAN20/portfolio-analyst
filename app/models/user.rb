class User < ApplicationRecord
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable

  belongs_to :organization
  has_many :portfolios, dependent: :destroy
  has_many :holdings, through: :portfolios
  has_many :ai_reports, through: :portfolios
  has_many :ai_messages, dependent: :destroy

  enum :role, {
    investor: "investor",
    supervisor: "supervisor",
    admin: "admin"
  }, default: :investor, validate: true

  validates :role, presence: true
end
