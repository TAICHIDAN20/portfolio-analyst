Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  devise_for :users

  root "home#index"

  resources :portfolios do
    resources :holdings, except: [ :index, :show ]
    resources :ai_reports, only: [ :create, :show, :update, :destroy ]
  end

  get "ai_chat", to: "ai_messages#index", as: :ai_chat
  resources :ai_messages, only: [ :index, :create ] do
    collection do
      delete :clear
    end
  end

  namespace :supervisor do
    get "/", to: "dashboard#index", as: :dashboard
    get "members/:id", to: "dashboard#member", as: :member
    get "portfolios/:id", to: "dashboard#portfolio", as: :portfolio
  end

  namespace :admin do
    get "/", to: "dashboard#index", as: :dashboard
    get "dashboard", to: "dashboard#index"
  end
end
