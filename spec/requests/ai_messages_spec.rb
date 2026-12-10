require "rails_helper"

RSpec.describe "AI Advisor Chat (AiMessages)", type: :request do
  let(:investor) { create(:user) }
  let(:other_user) { create(:user, organization: investor.organization) }
  let!(:portfolio) { create(:portfolio, :with_holdings, user: investor, name: "My Core Portfolio") }
  let!(:other_portfolio) { create(:portfolio, :with_holdings, user: other_user, name: "Other Private Portfolio") }

  before do
    sign_in investor
    stub_request(:get, /api\.coingecko\.com/)
      .to_return(status: 200, body: { bitcoin: { usd: 91_000 }, ethereum: { usd: 3_500 } }.to_json)
  end

  it "renders the interactive AI Agent Chat webpage and exchanges messages" do
    get ai_chat_path
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("AI Agent Portfolio Chat & Analysis")

    expect {
      post ai_messages_path, params: {
        ai_message: { content: "What is my risk exposure?", portfolio_id: portfolio.id }
      }
    }.to change(investor.ai_messages, :count).by(2)

    expect(response).to redirect_to(ai_chat_path(portfolio_id: portfolio.id))

    get ai_chat_path(portfolio_id: portfolio.id)
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("What is my risk exposure?", "Risk Assessment")
  end

  it "supports asking AI directly from a portfolio page and returning to that portfolio" do
    post ai_messages_path, params: {
      return_to_portfolio: "1",
      ai_message: { content: "Summarize my profit and loss", portfolio_id: portfolio.id }
    }
    expect(response).to redirect_to(portfolio_path(portfolio, anchor: "ai-advisor-chat"))
  end

  it "rejects blank prompts and blocks chatting against another user's portfolio_id" do
    expect {
      post ai_messages_path, params: { ai_message: { content: "   " } }
    }.not_to change(AiMessage, :count)
    expect(flash[:alert]).to include("Please enter a question")

    get ai_chat_path(portfolio_id: other_portfolio.id)
    expect(response).to redirect_to(ai_chat_path)
    expect(flash[:alert]).to include("Access denied")
  end

  it "clears the user's chat history cleanly" do
    GeminiChatService.new(user: investor, portfolio: portfolio, api_key: nil).call("Hello")
    expect(investor.ai_messages.count).to eq(2)

    delete clear_ai_messages_path(portfolio_id: portfolio.id)
    expect(response).to redirect_to(ai_chat_path(portfolio_id: portfolio.id))
    expect(investor.ai_messages.where(portfolio_id: portfolio.id).count).to eq(0)
  end
end
