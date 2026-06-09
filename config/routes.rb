Rails.application.routes.draw do
  resource :session

  # Purchases (create) + void modelled as a nested cancellation create.
  resources :purchases, only: %i[create] do
    resource :cancellation, only: %i[create], controller: "purchase_cancellations"
  end

  # Root → HomeController redirects by role (owner → dashboard, sales → sales)
  root "home#index"

  # Module section routes
  get "dashboard",  to: "dashboard#index",  as: :dashboard
  get "sales",      to: "sales#index",      as: :sales
  get "inventory",  to: "inventory#index",  as: :inventory
  get "production", to: "production#index", as: :production
  get "parties",    to: "parties#index",    as: :parties
  get "payments",   to: "payments#index",   as: :payments
  get "reports",    to: "reports#index",    as: :reports

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  get "up" => "rails/health#show", as: :rails_health_check
end
