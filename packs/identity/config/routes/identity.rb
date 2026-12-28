scope module: :identity do
  get "cadastro", to: "registrations#new", as: :signup
  post "cadastro", to: "registrations#create"

  get "entrar", to: "sessions#new", as: :login
  delete "sair", to: "sessions#destroy", as: :logout
end
