Rails.application.routes.draw do
  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  get "up" => "rails/health#show", as: :rails_health_check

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
