class AiReportsController < ApplicationController
  before_action :authenticate_user!
  before_action :enforce_non_supervisor!
  before_action -> { set_and_authorize_portfolio!(:portfolio_id) }

  def create
    report = GeminiAnalysisService.new(@portfolio).call
    redirect_to portfolio_ai_report_path(@portfolio, report),
                notice: "AI portfolio analysis generated successfully."
  rescue GeminiAnalysisService::EmptyPortfolioError => e
    redirect_to portfolio_path(@portfolio), alert: e.message
  end

  def show
    @ai_report = @portfolio.ai_reports.find_by(id: params[:id])
    return if @ai_report.present?

    redirect_to portfolio_path(@portfolio), alert: "AI report not found."
  end

  def update
    redirect_to portfolio_path(@portfolio), alert: "AI reports are immutable after generation."
  end

  def destroy
    redirect_to portfolio_path(@portfolio), alert: "AI reports are immutable after generation.", status: :see_other
  end
end
