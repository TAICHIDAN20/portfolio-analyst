FactoryBot.define do
  factory :organization do
    sequence(:name) { |n| "Investment Club #{n}" }
    description { "Multi-tenant digital asset research club." }
  end

  factory :user do
    association :organization
    sequence(:email) { |n| "member#{n}@example.org" }
    password { "Password123!" }
    password_confirmation { "Password123!" }
    role { "investor" }

    trait :admin do
      role { "admin" }
    end

    trait :supervisor do
      role { "supervisor" }
    end

    trait :investor do
      role { "investor" }
    end
  end

  factory :portfolio do
    association :user
    sequence(:name) { |n| "Growth Portfolio #{n}" }

    trait :with_holdings do
      after(:create) do |portfolio|
        create(:holding, portfolio: portfolio, coin_symbol: "BTC", quantity: 1.0, purchase_price: 60_000.0)
        create(:holding, portfolio: portfolio, coin_symbol: "ETH", quantity: 10.0, purchase_price: 3_000.0)
      end
    end
  end

  factory :holding do
    association :portfolio
    coin_symbol { "BTC" }
    quantity { 1.5 }
    purchase_price { 65_000.00 }
  end

  factory :ai_report do
    association :portfolio, :with_holdings, strategy: :create
    risk_score { 55 }
    diversification_score { 72 }
    recommendation { "Diversified exposure across BTC and ETH with balanced volatility." }
  end
end
