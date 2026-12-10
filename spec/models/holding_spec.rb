require "rails_helper"

RSpec.describe Holding, type: :model do
  describe "associations and validations" do
    it { is_expected.to belong_to(:portfolio) }
    it { is_expected.to validate_presence_of(:coin_symbol) }
    it { is_expected.to validate_numericality_of(:quantity).is_greater_than(0) }
    it { is_expected.to validate_numericality_of(:purchase_price).is_greater_than(0) }

    it "normalizes coin_symbol to uppercase before validation" do
      holding = build(:holding, coin_symbol: "  eth ")
      expect(holding).to be_valid
      expect(holding.coin_symbol).to eq("ETH")
    end

    it "rejects invalid coin symbols" do
      holding = build(:holding, coin_symbol: "B$C!")
      expect(holding).not_to be_valid
      expect(holding.errors[:coin_symbol]).to be_present
    end
  end

  describe "valuation and P/L calculations" do
    let(:holding) { build(:holding, coin_symbol: "BTC", quantity: 2.0, purchase_price: 50_000.0) }

    it "computes cost, current value, profit/loss, and P/L percentage" do
      expect(holding.total_cost).to eq(BigDecimal("100000.00"))
      expect(holding.current_value(75_000)).to eq(BigDecimal("150000.00"))
      expect(holding.profit_loss(75_000)).to eq(BigDecimal("50000.00"))
      expect(holding.profit_loss_percentage(75_000)).to eq(BigDecimal("50.00"))
    end

    it "falls back to purchase price when market price is nil" do
      expect(holding.current_value(nil)).to eq(BigDecimal("100000.00"))
      expect(holding.profit_loss(nil)).to eq(BigDecimal("0.00"))
    end
  end
end
