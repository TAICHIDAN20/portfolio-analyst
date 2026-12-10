require "rails_helper"

RSpec.describe AiReport, type: :model do
  describe "validations" do
    it "is valid when portfolio has at least one holding" do
      report = build(:ai_report)
      expect(report).to be_valid
    end

    it "rejects creation when portfolio has zero holdings" do
      empty_portfolio = create(:portfolio)
      report = build(:ai_report, portfolio: empty_portfolio)

      expect(report).not_to be_valid
      expect(report.errors[:portfolio]).to include("must have at least one holding before generating an AI report")
    end

    it "validates score ranges between 1 and 100" do
      portfolio = create(:portfolio, :with_holdings)
      invalid_low = build(:ai_report, portfolio: portfolio, risk_score: 0)
      invalid_high = build(:ai_report, portfolio: portfolio, diversification_score: 101)
      blank_rec = build(:ai_report, portfolio: portfolio, recommendation: "")

      expect(invalid_low).not_to be_valid
      expect(invalid_high).not_to be_valid
      expect(blank_rec).not_to be_valid
    end
  end

  describe "immutability business rule" do
    let!(:report) { create(:ai_report, risk_score: 55, diversification_score: 70, recommendation: "Original report") }

    it "marks persisted records as readonly and raises ActiveRecord::ReadOnlyRecord on update" do
      expect(report).to be_readonly

      expect {
        report.update!(recommendation: "Tampered report")
      }.to raise_error(ActiveRecord::ReadOnlyRecord)

      expect(report.reload.recommendation).to eq("Original report")
    end

    it "raises ActiveRecord::ReadOnlyRecord on destroy" do
      expect {
        report.destroy!
      }.to raise_error(ActiveRecord::ReadOnlyRecord)

      expect(AiReport.exists?(report.id)).to be(true)
    end
  end

  describe "classification labels" do
    let(:portfolio) { create(:portfolio, :with_holdings) }

    it "categorizes risk and diversification levels accurately" do
      high_risk = create(:ai_report, portfolio: portfolio, risk_score: 82, diversification_score: 25)
      mod_risk = create(:ai_report, portfolio: portfolio, risk_score: 50, diversification_score: 55)
      low_risk = create(:ai_report, portfolio: portfolio, risk_score: 22, diversification_score: 85)

      expect(high_risk.risk_level).to eq("High")
      expect(high_risk.diversification_level).to eq("Concentrated")

      expect(mod_risk.risk_level).to eq("Moderate")
      expect(mod_risk.diversification_level).to eq("Moderate")

      expect(low_risk.risk_level).to eq("Low")
      expect(low_risk.diversification_level).to eq("Strong")
    end
  end
end
