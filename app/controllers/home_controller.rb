class HomeController < ApplicationController
  def index
    if user_signed_in?
      redirect_to(current_user.supervisor? ? supervisor_dashboard_path : portfolios_path)
      return
    end

    @organizations_count = Organization.count
    @supported_coins = Holding::POPULAR_COINS.first(8).map(&:first)
  end
end
