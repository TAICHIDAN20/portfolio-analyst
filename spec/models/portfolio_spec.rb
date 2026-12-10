require "rails_helper"

RSpec.describe Portfolio, type: :model do
  subject { create(:portfolio) }

  describe "associations" do
    it { is_expected.to belong_to(:user) }
    it { is_expected.to have_many(:holdings).dependent(:destroy) }
    it { is_expected.to have_many(:ai_reports).dependent(:delete_all) }
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_length_of(:name).is_at_most(100) }
    it { is_expected.to validate_uniqueness_of(:name).scoped_to(:user_id).case_insensitive }

    it "allows different users to have portfolios with the same name" do
      p1 = create(:portfolio, name: "Core Crypto")
      p2 = build(:portfolio, name: "Core Crypto")
      expect(p1).to be_persisted
      expect(p2).to be_valid
    end
  end

  describe "financial calculations & scopes" do
    let(:user) { create(:user) }
    let(:portfolio) { create(:portfolio, user: user, name: "Alpha Layer-1") }
    let(:other_portfolio) { create(:portfolio, user: user, name: "Stable Reserve") }

    before do
      create(:holding, portfolio: portfolio, coin_symbol: "BTC", quantity: 1.0, purchase_price: 50_000.0)
      create(:holding, portfolio: portfolio, coin_symbol: "ETH", quantity: 10.0, purchase_price: 2_000.0)
      create(:holding, portfolio: other_portfolio, coin_symbol: "USDC", quantity: 5_000.0, purchase_price: 1.0)
    end

    it "calculates total cost, market value, profit/loss, and return percentage" do
      prices = { "BTC" => BigDecimal("80000"), "ETH" => BigDecimal("3500") }

      expect(portfolio.ready_for_analysis?).to be(true)
      expect(portfolio.coin_symbols).to contain_exactly("BTC", "ETH")
      expect(portfolio.total_cost).to eq(BigDecimal("70000.00"))
      expect(portfolio.total_market_value(prices)).to eq(BigDecimal("115000.00"))
      expect(portfolio.total_profit_loss(prices)).to eq(BigDecimal("45000.00"))
      expect(portfolio.total_return_percentage(prices)).to eq(BigDecimal("64.29"))
    end

    it "returns zero return percentage when portfolio has no holdings" do
      empty_portfolio = create(:portfolio)
      expect(empty_portfolio.ready_for_analysis?).to be(false)
      expect(empty_portfolio.total_return_percentage).to eq(BigDecimal("0"))
    end

    it "filters by search query across portfolio name and coin symbol" do
      expect(user.portfolios.search_by_query("Alpha")).to contain_exactly(portfolio)
      expect(user.portfolios.search_by_query("eth")).to contain_exactly(portfolio)
      expect(user.portfolios.search_by_query("")).to contain_exactly(portfolio, other_portfolio)
    end

    it "filters by coin symbol" do
      expect(user.portfolios.filter_by_coin("USDC")).to contain_exactly(other_portfolio)
      expect(user.portfolios.filter_by_coin("")).to contain_exactly(portfolio, other_portfolio)
    end

    it "can be destroyed cleanly even when immutable AI reports exist" do
      create(:ai_report, portfolio: portfolio)
      expect { portfolio.destroy! }.to change(Portfolio, :count).by(-1)
        .and change(AiReport, :count).by(-1)
    end
  end
end
