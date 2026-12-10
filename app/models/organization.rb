class Organization < ApplicationRecord
  has_many :users, dependent: :destroy
  has_many :portfolios, through: :users
  has_many :holdings, through: :portfolios
  has_many :ai_reports, through: :portfolios

  validates :name, presence: true,
                   uniqueness: { case_sensitive: false },
                   length: { maximum: 100 }
  validates :description, length: { maximum: 1000 }, allow_blank: true
end
