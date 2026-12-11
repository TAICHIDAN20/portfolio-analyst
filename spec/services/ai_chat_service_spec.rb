require "rails_helper"

RSpec.describe AiChatService do
  let(:user) { create(:user) }
  let(:portfolio) { create(:portfolio, user: user, name: "Alpha Vault") }

  before do
    stub_request(:get, /api\.coingecko\.com/)
      .to_return(
        status: 200,
        body: { bitcoin: { usd: 92_000 }, ethereum: { usd: 3_500 } }.to_json
      )
  end

  it "raises ArgumentError when message is blank" do
    expect {
      described_class.new(user: user).call("   ")
    }.to raise_error(ArgumentError)
  end

  it "calls live OpenRouter API when api_key is present and stores user + assistant messages" do
    create(:holding, portfolio: portfolio, coin_symbol: "BTC", quantity: 1.0, purchase_price: 60_000)

    openrouter_response = {
      choices: [
        {
          message: {
            content: "Your BTC position has a +$32,000 unrealized gain; consider partial rebalancing."
          }
        }
      ]
    }

    stub_request(:post, "https://openrouter.ai/api/v1/chat/completions")
      .with(headers: { "Authorization" => "Bearer sk-or-v1-live" })
      .to_return(status: 200, body: openrouter_response.to_json)

    reply = described_class.new(user: user, portfolio: portfolio, api_key: "sk-or-v1-live").call("How is my BTC doing?")

    expect(reply).to be_persisted
    expect(reply).to be_assistant
    expect(reply.content).to include("+$32,000")
    expect(user.ai_messages.count).to eq(2)
  end

  it "provides contextual risk, diversification, profit/loss, and empty-portfolio answers when api_key is blank or API fails" do
    empty_reply = described_class.new(user: user, api_key: nil).call("Hello AI!")
    expect(empty_reply.content).to include("don't have any active crypto holdings")

    create(:holding, portfolio: portfolio, coin_symbol: "BTC", quantity: 1.0, purchase_price: 60_000)
    create(:holding, portfolio: portfolio, coin_symbol: "ETH", quantity: 5.0, purchase_price: 3_000)

    risk_reply = described_class.new(user: user, portfolio: portfolio, api_key: nil).call("What is my risk?")
    div_reply = described_class.new(user: user, portfolio: portfolio, api_key: nil).call("How is my diversification?")
    pnl_reply = described_class.new(user: user, portfolio: portfolio, api_key: nil).call("Summarize my profit and loss")
    gen_reply = described_class.new(user: user, api_key: nil).call("Give me a quick overview")

    expect(risk_reply.content).to include("Risk Assessment")
    expect(div_reply.content).to include("Allocation & Diversification")
    expect(pnl_reply.content).to include("Performance Summary")
    expect(gen_reply.content).to include("Portfolio Snapshot")

    stub_request(:post, /openrouter\.ai/).to_return(status: 500, body: "Error")
    fallback_reply = described_class.new(user: user, portfolio: portfolio, api_key: "sk-or-v1-broken").call("What is my risk?")
    expect(fallback_reply.content).to include("Risk Assessment")
  end
end
