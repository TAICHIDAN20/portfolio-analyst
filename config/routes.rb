Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  devise_for :users

  root "home#index"

  resources :portfolios do
    resources :holdings, except: [ :index, :show ]
    resources :ai_reports, only: [ :create, :show, :update, :destroy ]
  end

  namespace :admin do
    get "/", to: "dashboard#index", as: :dashboard
    get "dashboard", to: "dashboard#index"
  end
end
