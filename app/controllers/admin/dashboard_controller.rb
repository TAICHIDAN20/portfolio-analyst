module Admin
  class DashboardController < ApplicationController
    before_action :authenticate_user!
    before_action :require_admin!

    def index
      @organization = current_user.organization
      @all_org_users = @organization.users.includes(portfolios: [ :holdings, :ai_reports ]).order(:email)

      @total_users_count = @all_org_users.size
      @admins_count = @all_org_users.count(&:admin?)
      @supervisors_count = @all_org_users.count(&:supervisor?)
      @investors_count = @all_org_users.count(&:investor?)

      @org_portfolios = @all_org_users.flat_map(&:portfolios)
      @total_portfolios_count = @org_portfolios.size
      @org_holdings = @org_portfolios.flat_map(&:holdings)
      @total_holdings_count = @org_holdings.size

      cg_service = CoinGeckoService.new(force_refresh: params[:refresh_prices].present?)
      @aggregate = PortfolioValuationService.aggregate_for_portfolios(@org_portfolios, coin_gecko_service: cg_service)

      @org_ai_reports = @org_portfolios.flat_map(&:ai_reports)
      @total_reports_count = @org_ai_reports.size
      if @org_ai_reports.any?
        @avg_risk_score = (@org_ai_reports.sum(&:risk_score).to_f / @total_reports_count).round(1)
        @avg_diversification_score = (@org_ai_reports.sum(&:diversification_score).to_f / @total_reports_count).round(1)
      end

      @asset_summary = build_asset_summary(@org_holdings, @aggregate[:prices])
      @users = filter_users(@all_org_users)
    end

    private

    def require_admin!
      return if current_user.admin?

      redirect_to portfolios_path, alert: "Access denied. Only organization admins can access the admin dashboard."
    end

    def filter_users(users)
      filtered = users
      if params[:role].present? && User.roles.key?(params[:role])
        filtered = filtered.select { |u| u.role == params[:role] }
      end
      if params[:query].present?
        q = params[:query].strip.downcase
        filtered = filtered.select { |u| u.email.downcase.include?(q) }
      end
      filtered
    end

    def build_asset_summary(holdings, prices)
      grouped = holdings.group_by(&:coin_symbol)
      grouped.map do |symbol, list|
        total_qty = list.sum(&:quantity).to_d
        total_cost = list.sum(&:total_cost).to_d.round(2)
        market_val = list.sum { |h| h.current_value(prices[symbol]) }.to_d.round(2)
        {
          coin_symbol: symbol,
          holders_count: list.map { |h| h.portfolio.user_id }.uniq.size,
          total_quantity: total_qty,
          total_cost: total_cost,
          market_value: market_val,
          profit_loss: (market_val - total_cost).round(2)
        }
      end.sort_by { |entry| -entry[:market_value] }
    end
  end
end
