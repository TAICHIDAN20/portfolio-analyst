class HoldingsController < ApplicationController
  before_action :authenticate_user!
  before_action :enforce_non_supervisor!
  before_action -> { set_and_authorize_portfolio!(:portfolio_id) }
  before_action :set_holding!, only: [ :edit, :update, :destroy ]

  def new
    @holding = @portfolio.holdings.build
  end

  def create
    @holding = @portfolio.holdings.build(holding_params)

    if @holding.save
      redirect_to portfolio_path(@portfolio), notice: "Added #{@holding.coin_symbol} holding to #{@portfolio.name}."
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    if @holding.update(holding_params)
      redirect_to portfolio_path(@portfolio), notice: "Updated #{@holding.coin_symbol} holding."
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    symbol = @holding.coin_symbol
    @holding.destroy
    redirect_to portfolio_path(@portfolio), notice: "Removed #{symbol} holding.", status: :see_other
  end

  private

  def set_holding!
    @holding = @portfolio.holdings.find_by(id: params[:id])
    return if @holding.present?

    redirect_to portfolio_path(@portfolio), alert: "Holding not found."
  end

  def holding_params
    params.require(:holding).permit(:coin_symbol, :quantity, :purchase_price)
  end
end
