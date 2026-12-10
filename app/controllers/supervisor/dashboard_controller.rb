module Supervisor
  class DashboardController < ApplicationController
    before_action :authenticate_user!
    before_action :require_supervisor!

    def index
      @organization = current_user.organization
      @club_members = @organization.users
                                   .where(role: [ "investor", "admin" ])
                                   .includes(portfolios: [ :holdings, :ai_reports ])
                                   .order(:email)

      @org_portfolios = @club_members.flat_map(&:portfolios)
      cg_service = CoinGeckoService.new(force_refresh: params[:refresh_prices].present?)
      @aggregate = PortfolioValuationService.aggregate_for_portfolios(@org_portfolios, coin_gecko_service: cg_service)

      @org_reports = @org_portfolios.flat_map(&:ai_reports)
      if @org_reports.any?
        @avg_risk_score = (@org_reports.sum(&:risk_score).to_f / @org_reports.size).round(1)
        @avg_diversification_score = (@org_reports.sum(&:diversification_score).to_f / @org_reports.size).round(1)
        @high_risk_portfolios_count = @org_portfolios.count { |p| p.latest_ai_report&.risk_score.to_i >= 70 }
      else
        @high_risk_portfolios_count = 0
      end

      @member_summaries = build_member_summaries(@club_members, @aggregate[:valuations])
    end

    def member
      @organization = current_user.organization
      @member = @organization.users
                             .where(role: [ "investor", "admin" ])
                             .includes(portfolios: [ :holdings, :ai_reports ])
                             .find_by(id: params[:id])

      if @member.nil?
        redirect_to supervisor_dashboard_path, alert: "Club member not found in your organization."
        return
      end

      @portfolios = @member.portfolios.order(created_at: :desc)
      @member_aggregate = PortfolioValuationService.aggregate_for_portfolios(@portfolios)
    end

    def portfolio
      @organization = current_user.organization
      @portfolio = @organization.portfolios
                                .includes(:user, :holdings, :ai_reports)
                                .find_by(id: params[:id])

      if @portfolio.nil?
        redirect_to supervisor_dashboard_path, alert: "Portfolio not found in your organization."
        return
      end

      @valuation = PortfolioValuationService.new(@portfolio).call
      @ai_reports = @portfolio.ai_reports.order(created_at: :desc, id: :desc)
    end

    private

    def require_supervisor!
      return if current_user.supervisor?

      redirect_to portfolios_path,
                  alert: "Access denied. Only Club Supervisors can inspect club member performances and risk details."
    end

    def build_member_summaries(members, valuations)
      filtered = members
      if params[:query].present?
        q = params[:query].strip.downcase
        filtered = filtered.select { |m| m.email.downcase.include?(q) }
      end

      filtered.map do |member|
        member_vals = member.portfolios.filter_map { |p| valuations[p] }
        cost = member_vals.sum(&:total_cost).to_d.round(2)
        val = member_vals.sum(&:total_value).to_d.round(2)
        pnl = (val - cost).round(2)
        ret_pct = cost.positive? ? ((pnl / cost) * 100).round(2) : BigDecimal("0")

        latest_reports = member.portfolios.filter_map(&:latest_ai_report)
        avg_risk = latest_reports.any? ? (latest_reports.sum(&:risk_score).to_f / latest_reports.size).round(0) : nil
        avg_div = latest_reports.any? ? (latest_reports.sum(&:diversification_score).to_f / latest_reports.size).round(0) : nil

        {
          user: member,
          portfolios_count: member.portfolios.size,
          holdings_count: member.portfolios.sum { |p| p.holdings.size },
          total_cost: cost,
          total_value: val,
          profit_loss: pnl,
          return_percentage: ret_pct,
          avg_risk_score: avg_risk,
          avg_diversification_score: avg_div
        }
      end
    end
  end
end
