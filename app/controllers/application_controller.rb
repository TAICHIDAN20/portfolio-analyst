class ApplicationController < ActionController::Base
  allow_browser versions: :modern

  before_action :configure_permitted_parameters, if: :devise_controller?

  protected

  def configure_permitted_parameters
    devise_parameter_sanitizer.permit(:sign_up, keys: [ :organization_id ])
  end

  def after_sign_in_path_for(_resource)
    portfolios_path
  end

  def set_and_authorize_portfolio!(param_key = :id)
    @portfolio = Portfolio.includes(:holdings, :ai_reports).find_by(id: params[param_key])
    if @portfolio.nil?
      redirect_to portfolios_path, alert: "Portfolio not found."
    elsif @portfolio.user_id != current_user.id
      redirect_to portfolios_path, alert: "Access denied. You may only access your own portfolios."
    end
  end
end
