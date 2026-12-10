require "rails_helper"

RSpec.describe ApplicationHelper, type: :helper do
  it "formats USD, crypto quantities, and signed percentages cleanly" do
    expect(helper.format_usd(1234.5)).to eq("$1,234.50")
    expect(helper.format_crypto_quantity(1.25000000)).to eq("1.25")
    expect(helper.format_signed_usd(250)).to eq("+$250.00")
    expect(helper.format_signed_usd(-50)).to eq("-$50.00")
    expect(helper.format_signed_pct(12.345)).to eq("+12.35%")
    expect(helper.format_signed_pct(-4.2)).to eq("-4.20%")
  end

  it "returns appropriate CSS badge and text classes for P/L and AI scores" do
    expect(helper.pnl_badge_class(10)).to include("success")
    expect(helper.pnl_badge_class(-10)).to include("danger")
    expect(helper.pnl_badge_class(0)).to include("secondary")

    expect(helper.pnl_text_class(10)).to include("text-success")
    expect(helper.pnl_text_class(-10)).to include("text-danger")
    expect(helper.pnl_text_class(0)).to include("text-muted")

    expect(helper.risk_badge_class(75)).to include("bg-danger")
    expect(helper.risk_badge_class(50)).to include("bg-warning")
    expect(helper.risk_badge_class(25)).to include("bg-success")

    expect(helper.diversification_badge_class(80)).to include("bg-success")
    expect(helper.diversification_badge_class(50)).to include("bg-info")
    expect(helper.diversification_badge_class(20)).to include("bg-warning")
  end
end
