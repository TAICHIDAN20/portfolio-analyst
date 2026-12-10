class PortfoliosController < ApplicationController
  before_action :authenticate_user!
  before_action :enforce_non_supervisor!
  before_action -> { set_and_authorize_portfolio!(:id) }, only: [ :show, :edit, :update, :destroy ]

  def index
    @available_coins = current_user.holdings.distinct.order(:coin_symbol).pluck(:coin_symbol)
    @portfolios = current_user.portfolios
                              .includes(:holdings, :ai_reports)
                              .search_by_query(params[:query])
                              .filter_by_coin(params[:coin_symbol])
                              .order(created_at: :desc)

    cg_service = CoinGeckoService.new(force_refresh: params[:refresh_prices].present?)
    @aggregate = PortfolioValuationService.aggregate_for_portfolios(@portfolios, coin_gecko_service: cg_service)
  end

  def show
    cg_service = CoinGeckoService.new(force_refresh: params[:refresh_prices].present?)
    @valuation = PortfolioValuationService.new(@portfolio, coin_gecko_service: cg_service).call
    @ai_reports = @portfolio.ai_reports.order(created_at: :desc, id: :desc)
    @portfolio_messages = current_user.ai_messages.where(portfolio_id: @portfolio.id).order(created_at: :asc, id: :asc).last(10)
    @holding = @portfolio.holdings.build
  end

  def new
    @portfolio = current_user.portfolios.build
  end

  def create
    @portfolio = current_user.portfolios.build(portfolio_params)

    if @portfolio.save
      redirect_to portfolio_path(@portfolio), notice: "Portfolio '#{@portfolio.name}' was successfully created."
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    if @portfolio.update(portfolio_params)
      redirect_to portfolio_path(@portfolio), notice: "Portfolio was successfully updated."
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    name = @portfolio.name
    @portfolio.destroy
    redirect_to portfolios_path, notice: "Portfolio '#{name}' was deleted.", status: :see_other
  end

  private

  def portfolio_params
    params.require(:portfolio).permit(:name)
  end
end
