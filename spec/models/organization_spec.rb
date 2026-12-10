require "rails_helper"

RSpec.describe Organization, type: :model do
  subject { build(:organization) }

  describe "associations" do
    it { is_expected.to have_many(:users).dependent(:destroy) }
    it { is_expected.to have_many(:portfolios).through(:users) }
    it { is_expected.to have_many(:holdings).through(:portfolios) }
    it { is_expected.to have_many(:ai_reports).through(:portfolios) }
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_uniqueness_of(:name).case_insensitive }
    it { is_expected.to validate_length_of(:name).is_at_most(100) }
    it { is_expected.to validate_length_of(:description).is_at_most(1000) }
  end
end
