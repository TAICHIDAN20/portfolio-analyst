class AiMessagesController < ApplicationController
  before_action :authenticate_user!
  before_action :enforce_non_supervisor!
  before_action :load_selected_portfolio

  def index
    @portfolios = current_user.portfolios.includes(:holdings, :ai_reports).order(:name)
    scoped = @selected_portfolio ? [ @selected_portfolio ] : @portfolios.to_a
    @context_aggregate = PortfolioValuationService.aggregate_for_portfolios(scoped)
    @messages = current_user.ai_messages
                            .where(portfolio_id: @selected_portfolio&.id)
                            .order(created_at: :asc, id: :asc)
  end

  def create
    prompt = params.dig(:ai_message, :content).to_s.strip
    if prompt.blank?
      redirect_back_target(alert: "Please enter a question for the AI Advisor.")
      return
    end

    GeminiChatService.new(user: current_user, portfolio: @selected_portfolio).call(prompt)
    redirect_back_target(notice: "AI Advisor replied.")
  end

  def clear
    current_user.ai_messages.where(portfolio_id: @selected_portfolio&.id).delete_all
    redirect_to ai_chat_path(portfolio_id: @selected_portfolio&.id),
                notice: "Cleared AI chat conversation history.",
                status: :see_other
  end

  private

  def load_selected_portfolio
    raw_id = params[:portfolio_id] || params.dig(:ai_message, :portfolio_id)
    return if raw_id.blank?

    @selected_portfolio = current_user.portfolios.includes(:holdings, :ai_reports).find_by(id: raw_id)
    return if @selected_portfolio.present?

    redirect_to ai_chat_path, alert: "Access denied. You may only chat about your own portfolios."
  end

  def redirect_back_target(flash_opts)
    if params[:return_to_portfolio].present? && @selected_portfolio.present?
      redirect_to portfolio_path(@selected_portfolio, anchor: "ai-advisor-chat"), **flash_opts
    else
      redirect_to ai_chat_path(portfolio_id: @selected_portfolio&.id), **flash_opts
    end
  end
end
