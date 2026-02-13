Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  resources :comments, only: %i[index show create edit update destroy]
  root "comments#index"
end
