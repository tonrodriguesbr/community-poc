scope module: :identity do
  get "cadastro", to: "registrations#new", as: :signup
  post "cadastro", to: "registrations#create"

  get "entrar", to: "sessions#new", as: :login
  post "entrar", to: "sessions#create"
  delete "sair", to: "sessions#destroy", as: :logout
end
