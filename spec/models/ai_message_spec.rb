require "rails_helper"

RSpec.describe AiMessage, type: :model do
  let(:user) { create(:user) }
  let(:own_portfolio) { create(:portfolio, user: user) }
  let(:other_portfolio) { create(:portfolio) }

  it "is valid with user sender_role and own portfolio or nil portfolio" do
    msg1 = described_class.new(user: user, sender_role: "user", content: "How risky is my portfolio?")
    msg2 = described_class.new(user: user, portfolio: own_portfolio, sender_role: "assistant", content: "Moderate risk.")

    expect(msg1).to be_valid
    expect(msg2).to be_valid
  end

  it "rejects blank content or another user's portfolio" do
    blank_msg = described_class.new(user: user, sender_role: "user", content: "")
    cross_user_msg = described_class.new(user: user, portfolio: other_portfolio, sender_role: "user", content: "Peek")

    expect(blank_msg).not_to be_valid
    expect(cross_user_msg).not_to be_valid
    expect(cross_user_msg.errors[:portfolio]).to include("must belong to the signed-in user")
  end
end
