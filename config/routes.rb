Rails.application.routes.draw do
  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  get "up" => "rails/health#show", as: :rails_health_check
  get "metrics" => "metrics#show", as: :metrics

  # Progressive Web App manifest and service worker for device installation
  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest, defaults: { format: :json }
  get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker, defaults: { format: :js }

  resources :products do
    collection do
      get :lookup
      post :bulk_adjust_prices
    end
  end

  resources :customers do
    collection do
      get :lookup
    end
    member do
      post :adjust_points
      get :export_data
      post :forget
    end
  end

  get "cashier" => "cashier#show", as: :cashier
  post "cashier/loyalty_preview" => "cashier#loyalty_preview", as: :cashier_loyalty_preview
  get "stock" => "stock#index", as: :stock
  post "stock/adjust" => "stock#adjust", as: :adjust_stock
  get "sales" => "sales#index", as: :sales

  get "loyalty" => "loyalty#index", as: :loyalty
  patch "loyalty/settings" => "loyalty#update_settings", as: :loyalty_settings
  post "loyalty/rules" => "loyalty#create_rule", as: :loyalty_rules
  post "loyalty/rules/:id/toggle" => "loyalty#toggle_rule", as: :toggle_loyalty_rule
  delete "loyalty/rules/:id" => "loyalty#destroy_rule", as: :loyalty_rule

  get "fiscal" => "fiscal#index", as: :fiscal
  patch "fiscal/settings" => "fiscal#update_settings", as: :fiscal_settings
  post "fiscal/generate_csr" => "fiscal#generate_csr", as: :fiscal_generate_csr
  patch "fiscal/upload_certificate" => "fiscal#upload_certificate", as: :fiscal_upload_certificate
  post "fiscal/test_connection" => "fiscal#test_connection", as: :fiscal_test_connection
  resources :invoices, only: [ :index, :show, :create ] do
    collection do
      get :export
      get :batch_import
      post :batch_import, action: :create_batch_import
    end
    member do
      get :thermal
      post :credit_note
    end
  end

  get "hola" => "landing#show", as: :landing
  get "precios" => "landing#show", as: :pricing
  get "instalar" => "landing#install", as: :install
  get "calculadora-monotributo" => "landing#monotributo_calculator", as: :monotributo_calculator
  get "facturitas-alternativa" => "landing#facturitas_alternative", as: :facturitas_alternative
  get "privacidad" => "landing#privacy", as: :privacy
  get "terminos" => "landing#terms", as: :terms

  get "demo" => "demo#show", as: :demo
  post "demo/start" => "demo#start", as: :demo_start
  post "demo/reset" => "demo#reset", as: :demo_reset

  get "user/edit" => "users#edit", as: :edit_current_user
  get "user/export_data" => "users#export_store_data", as: :export_store_data
  post "user/close_account" => "users#close_account", as: :close_store_account
  get "billing" => "billing#show", as: :billing
  post "billing/checkout" => "billing#checkout", as: :billing_checkout
  get "billing/success" => "billing#success", as: :billing_success
  get "billing/failure" => "billing#failure", as: :billing_failure
  post "billing/mock_approve" => "billing#mock_approve", as: :billing_mock_approve
  post "billing/downgrade" => "billing#downgrade", as: :billing_downgrade
  get "signup" => "users#new", as: :signup
  match "logout" => "sessions#destroy", as: :logout, via: [ :get, :delete ]
  get "login" => "sessions#new", as: :login

  resources :sessions, only: [ :new, :create, :destroy ]
  resources :users, only: [ :new, :create, :edit, :update ]
  resources :cashiers, path: "cajeros", as: :store_cashiers, only: [ :create, :destroy ] do
    member do
      patch :reset_password
    end
  end
  resources :orders, only: [ :new, :create, :show ] do
    member do
      get :status
      get :thermal
      post :cancel
      post :simulate
      post :confirm_transfer
    end
  end

  get "pay/:token" => "public/checkouts#show", as: :public_checkout
  post "pay/:token/confirm" => "public/checkouts#confirm", as: :confirm_public_checkout
  get "fidelidad/:code" => "public/loyalty_cards#show", as: :public_loyalty_card
  get "fidelidad/:code/manifest" => "public/loyalty_cards#manifest", as: :public_loyalty_card_manifest
  post "fidelidad/:code/forget" => "public/loyalty_cards#forget", as: :forget_public_loyalty_card
  get "fidelidad-anonimizada" => "public/loyalty_cards#forgotten", as: :forgotten_public_loyalty_card
  get "factura/:token" => "public/invoices#show", as: :public_invoice

  namespace :webhooks do
    post "mercado_pago" => "mercado_pago#create", as: :mercado_pago
  end

  root "orders#new"
end
