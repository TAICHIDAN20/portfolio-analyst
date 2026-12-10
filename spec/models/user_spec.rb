require "rails_helper"

RSpec.describe User, type: :model do
  subject { build(:user) }

  describe "associations" do
    it { is_expected.to belong_to(:organization) }
    it { is_expected.to have_many(:portfolios).dependent(:destroy) }
    it { is_expected.to have_many(:holdings).through(:portfolios) }
    it { is_expected.to have_many(:ai_reports).through(:portfolios) }
  end

  describe "validations and roles" do
    it { is_expected.to validate_presence_of(:email) }

    it "defaults to investor role" do
      org = create(:organization)
      user = User.new(email: "new@club.org", password: "Password123!", organization: org)
      expect(user.role).to eq("investor")
      expect(user).to be_investor
      expect(user).not_to be_admin
    end

    it "supports admin role" do
      admin = create(:user, :admin)
      expect(admin).to be_admin
      expect(admin).not_to be_investor
    end

    it "rejects invalid role values" do
      user = build(:user)
      user.role = "superadmin"
      expect(user).not_to be_valid
      expect(user.errors[:role]).to be_present
    end

    it "requires belonging to an organization" do
      user = build(:user, organization: nil)
      expect(user).not_to be_valid
      expect(user.errors[:organization]).to be_present
    end
  end
end
