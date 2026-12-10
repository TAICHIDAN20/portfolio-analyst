class HomeController < ApplicationController
  def index
    if user_signed_in?
      redirect_to portfolios_path
      return
    end

    @organizations_count = Organization.count
    @supported_coins = Holding::POPULAR_COINS.first(8).map(&:first)
  end
end
