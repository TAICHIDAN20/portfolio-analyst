require "rails_helper"

RSpec.describe AiProviderClient do
  describe "provider auto-detection from API key format" do
    it "auto-detects OpenRouter, Groq, GitHub Models, DeepSeek, OpenAI, and Gemini keys" do
      expect(described_class.new(api_key: "sk-or-v1-abc123").provider).to eq(:openrouter)
      expect(described_class.new(api_key: "gsk_abc123").provider).to eq(:groq)
      expect(described_class.new(api_key: "github_pat_abc123").provider).to eq(:github)
      expect(described_class.new(api_key: "ghp_abc123").provider).to eq(:github)
      expect(described_class.new(api_key: "sk-proj-abc123").provider).to eq(:openai)
      expect(described_class.new(api_key: "sk-deepseek123").provider).to eq(:deepseek)
      expect(described_class.new(api_key: "AIzaSyAbc123").provider).to eq(:gemini)
    end

    it "supports explicit provider and custom base_url overrides" do
      custom = described_class.new(api_key: "token123", base_url: "https://api.siliconflow.cn/v1/chat/completions")
      expect(custom.provider).to eq(:custom_openai)
      expect(custom.provider_label).to eq("Custom OpenAI-Compatible AI")

      explicit = described_class.new(api_key: "custom-key", provider: "groq")
      expect(explicit.provider).to eq(:groq)
      expect(explicit.provider_label).to eq("Groq Cloud AI")
    end
  end

  describe "#complete and #generate_json with HK-accessible OpenAI-compatible providers" do
    it "calls OpenRouter chat completions with Bearer auth and parses JSON responses" do
      stub_request(:post, "https://openrouter.ai/api/v1/chat/completions")
        .with(headers: { "Authorization" => "Bearer sk-or-v1-hktest" })
        .to_return(
          status: 200,
          body: {
            choices: [
              {
                message: {
                  content: "```json\n{\"risk_score\": 58, \"diversification_score\": 81, \"recommendation\": \"Balanced via OpenRouter.\"}\n```"
                }
              }
            ]
          }.to_json
        )

      client = described_class.new(api_key: "sk-or-v1-hktest")
      parsed = client.generate_json(prompt: "Analyze portfolio")

      expect(parsed["risk_score"]).to eq(58)
      expect(parsed["diversification_score"]).to eq(81)
      expect(parsed["recommendation"]).to eq("Balanced via OpenRouter.")
    end

    it "calls Groq chat completions for multi-turn investor chat" do
      stub_request(:post, "https://api.groq.com/openai/v1/chat/completions")
        .with(headers: { "Authorization" => "Bearer gsk_hkfree" })
        .to_return(
          status: 200,
          body: {
            choices: [
              { message: { content: "Groq Llama analysis: Your ETH allocation is 35%." } }
            ]
          }.to_json
        )

      client = described_class.new(api_key: "gsk_hkfree")
      reply = client.complete(
        messages: [ { role: "user", content: "Check my ETH weight" } ],
        system_instruction: "Portfolio context"
      )

      expect(reply).to include("Groq Llama analysis")
    end
  end
end
