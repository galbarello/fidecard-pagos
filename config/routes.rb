Rails.application.routes.draw do
  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  get "up" => "rails/health#show", as: :rails_health_check

  # Progressive Web App manifest and service worker for device installation
  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest, defaults: { format: :json }
  get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker, defaults: { format: :js }

  resources :cards

  get "user/edit" => "users#edit", as: :edit_current_user
  get "signup" => "users#new", as: :signup
  match "logout" => "sessions#destroy", as: :logout, via: [ :get, :delete ]
  get "login" => "sessions#new", as: :login

  resources :sessions, only: [ :new, :create, :destroy ]
  resources :users, only: [ :new, :create, :edit, :update ]
  resources :orders, only: [ :new, :create ]

  root "orders#new"
end
