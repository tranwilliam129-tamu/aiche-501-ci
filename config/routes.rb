Rails.application.routes.draw do
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  root "home#index"
  get "help", to: "help#show", as: :help
  get "analytics", to: "analytics#index", as: :analytics
  get "events/:id/summary", to: "analytics#show", as: :event_summary
  post "/auth/google_oauth2", to: "sessions#unavailable", as: :google_sign_in
  get "/auth/google_oauth2/callback", to: "sessions#create", as: :google_callback
  get "/auth/failure", to: "sessions#failure", as: :authentication_failure
  delete "/sign_out", to: "sessions#destroy", as: :sign_out
  resource :profile, controller: "members", only: [ :show, :edit, :update ]
  resources :members, only: [ :index, :show, :new, :create, :edit, :update, :destroy ] do
    get :leaderboard, on: :collection
    patch :update_role, on: :member
    get :bulk_new, on: :collection
    post :bulk_create, on: :collection
  end
  resources :event_types, except: :show
  resources :events, only: [ :index, :show, :new, :create, :edit, :update ] do
    get :summary, on: :collection
    resource :check_in_code, only: [ :create, :update ]
    resources :attendances, only: [ :create, :destroy ]
    post "attendances/manual", to: "attendances#manual", as: :manual_attendances
  end
end
