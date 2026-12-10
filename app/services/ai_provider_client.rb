require "net/http"
require "openssl"
require "json"

class AiProviderClient
  class ApiError < StandardError; end

  GEMINI_ENDPOINT_TEMPLATE = "https://generativelanguage.googleapis.com/v1beta/models/%<model>s:generateContent".freeze

  OPENAI_COMPATIBLE_PROVIDERS = {
    openrouter: {
      label: "OpenRouter AI",
      url: "https://openrouter.ai/api/v1/chat/completions",
      default_model: "openrouter/free"
    },
    groq: {
      label: "Groq Cloud AI",
      url: "https://api.groq.com/openai/v1/chat/completions",
      default_model: "llama-3.3-70b-versatile"
    },
    github: {
      label: "GitHub Models AI",
      url: "https://models.inference.ai.azure.com/chat/completions",
      default_model: "gpt-4o-mini"
    },
    deepseek: {
      label: "DeepSeek AI",
      url: "https://api.deepseek.com/chat/completions",
      default_model: "deepseek-chat"
    },
    openai: {
      label: "OpenAI",
      url: "https://api.openai.com/v1/chat/completions",
      default_model: "gpt-4o-mini"
    }
  }.freeze

  attr_reader :api_key, :provider, :model

  def self.resolved_api_key(explicit_key = :not_provided)
    return explicit_key unless explicit_key == :not_provided

    ENV["AI_API_KEY"].presence || ENV["GEMINI_API_KEY"].presence
  end

  def self.active_provider_label
    key = resolved_api_key
    return nil if key.blank?

    new(api_key: key).provider_label
  end

  def initialize(api_key: :not_provided, model: nil, provider: ENV["AI_PROVIDER"], base_url: ENV["AI_BASE_URL"])
    @api_key = self.class.resolved_api_key(api_key)
    @base_url = base_url
    @provider = detect_provider(@api_key.to_s, provider)
    @model = resolve_model(model)
  end

  def configured?
    @api_key.present?
  end

  def provider_label
    return "Custom OpenAI-Compatible AI" if @provider == :custom_openai
    return "Google Gemini AI" if @provider == :gemini

    OPENAI_COMPATIBLE_PROVIDERS.dig(@provider, :label) || "Live AI"
  end

  def generate_json(prompt:, temperature: 0.3)
    raw = complete(
      messages: [ { role: "user", content: prompt } ],
      temperature: temperature,
      json_mode: true
    )
    cleaned = raw.gsub(/\A```(?:json)?\s*|\s*```\z/m, "").strip
    json_slice = cleaned[/\{.*\}/m] || cleaned
    JSON.parse(json_slice)
  end

  def complete(messages:, system_instruction: nil, temperature: 0.4, json_mode: false)
    raise ApiError, "AI API key is not configured" unless configured?

    if @provider == :gemini
      request_gemini(messages: messages, system_instruction: system_instruction, temperature: temperature, json_mode: json_mode)
    else
      request_openai_compatible(messages: messages, system_instruction: system_instruction, temperature: temperature)
    end
  end

  private

  def detect_provider(key, explicit_provider)
    if explicit_provider.present?
      sym = explicit_provider.to_s.strip.downcase.to_sym
      return sym if sym == :gemini || OPENAI_COMPATIBLE_PROVIDERS.key?(sym)
    end

    return :custom_openai if @base_url.present?
    return :openrouter if key.start_with?("sk-or-")
    return :groq if key.start_with?("gsk_")
    return :github if key.start_with?("github_pat_", "ghp_")
    return :openai if key.start_with?("sk-proj-")
    return :deepseek if key.start_with?("sk-")

    :gemini
  end

  def resolve_model(explicit_model)
    return explicit_model if explicit_model.present?
    return ENV["AI_MODEL"] if ENV["AI_MODEL"].present?

    if @provider == :gemini
      ENV.fetch("GEMINI_MODEL", "gemini-2.5-flash")
    elsif @provider == :custom_openai
      "gpt-4o-mini"
    else
      OPENAI_COMPATIBLE_PROVIDERS.dig(@provider, :default_model)
    end
  end

  def request_gemini(messages:, system_instruction:, temperature:, json_mode:)
    uri = URI(format(GEMINI_ENDPOINT_TEMPLATE, model: @model))
    http = build_https_client(uri)

    request = Net::HTTP::Post.new(uri)
    request["Content-Type"] = "application/json"
    request["x-goog-api-key"] = @api_key

    payload = {
      contents: messages.map do |m|
        {
          role: m[:role].to_s == "assistant" ? "model" : "user",
          parts: [ { text: m[:content].to_s } ]
        }
      end,
      generationConfig: { temperature: temperature }
    }
    payload[:generationConfig][:responseMimeType] = "application/json" if json_mode
    payload[:systemInstruction] = { parts: [ { text: system_instruction } ] } if system_instruction.present?

    request.body = payload.to_json
    response = http.request(request)
    raise ApiError, "Gemini API HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)

    body = JSON.parse(response.body)
    text = body.dig("candidates", 0, "content", "parts", 0, "text").to_s.strip
    raise ApiError, "Empty response from Gemini API" if text.blank?

    text
  end

  def request_openai_compatible(messages:, system_instruction:, temperature:)
    endpoint = @provider == :custom_openai ? @base_url : OPENAI_COMPATIBLE_PROVIDERS.dig(@provider, :url)
    uri = URI(endpoint)
    http = build_https_client(uri)

    request = Net::HTTP::Post.new(uri)
    request["Content-Type"] = "application/json"
    request["Authorization"] = "Bearer #{@api_key}"
    if @provider == :openrouter
      request["HTTP-Referer"] = "https://portfolio-analyst.onrender.com"
      request["X-Title"] = "PortfolioAnalyst"
    end

    full_messages = []
    full_messages << { role: "system", content: system_instruction } if system_instruction.present?
    messages.each do |m|
      role = m[:role].to_s == "model" ? "assistant" : m[:role].to_s
      full_messages << { role: role, content: m[:content].to_s }
    end

    request.body = {
      model: @model,
      messages: full_messages,
      temperature: temperature
    }.to_json

    response = http.request(request)
    raise ApiError, "#{provider_label} HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)

    body = JSON.parse(response.body)
    text = body.dig("choices", 0, "message", "content").to_s.strip
    raise ApiError, "Empty response from #{provider_label}" if text.blank?

    text
  end

  def build_https_client(uri)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = (uri.scheme == "https")
    if http.use_ssl?
      http.verify_mode = OpenSSL::SSL::VERIFY_PEER
      http.cert_store = OpenSSL::X509::Store.new.tap(&:set_default_paths)
    end
    http.open_timeout = 8
    http.read_timeout = 20
    http
  end
end
