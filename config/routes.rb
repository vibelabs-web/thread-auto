Rails.application.routes.draw do
  root "dashboard#show"

  resource :registration, only: [ :new, :create ]
  resource :session, only: [ :new, :create, :destroy ]

  resources :posts do
    member do
      post :publish
    end
  end

  resource :calendar, only: :show, controller: :calendar
  resource :analytics, only: :show, controller: :analytics
  resources :ai_reports, only: [ :index, :show, :create ]
  resources :accounts, only: [ :index ] do
    collection do
      get "instagram/start", action: :instagram_start, as: :instagram_start
      get "instagram/callback", action: :instagram_callback, as: :instagram_callback
      get "threads/start", action: :threads_start, as: :threads_start
      get "threads/callback", action: :threads_callback, as: :threads_callback
      post :sync_imports
      delete :disconnect
    end
  end
  resource :settings, only: :show

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker
end
