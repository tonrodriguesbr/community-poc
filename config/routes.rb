Rails.application.routes.draw do
  root "weeks#show"

  # Cada módulo tem as próprias rotas, em packs/<módulo>/config/routes.
  draw :identity
  draw :learning
  draw :practice
  draw :community

  get "up", to: "rails/health#show", as: :rails_health_check
end
