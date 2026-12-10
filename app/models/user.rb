class User < ApplicationRecord
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable

  belongs_to :organization
  has_many :portfolios, dependent: :destroy
  has_many :holdings, through: :portfolios
  has_many :ai_reports, through: :portfolios

  enum :role, { investor: "investor", admin: "admin" }, default: :investor, validate: true

  validates :role, presence: true
end
