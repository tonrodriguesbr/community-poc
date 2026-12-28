# format: false faz /entrar.xyz ser uma página que não existe.
scope module: :identity, format: false do
  get "cadastro", to: "registrations#new", as: :signup
  post "cadastro", to: "registrations#create"

  get "entrar", to: "sessions#new", as: :login
  post "entrar", to: "sessions#create"
  delete "sair", to: "sessions#destroy", as: :logout
end
