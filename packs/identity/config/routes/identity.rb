# format: false faz /entrar.xyz ser uma página que não existe.
scope module: :identity, format: false do
  get "cadastro", to: "registrations#new", as: :signup
  post "cadastro", to: "registrations#create"

  get "entrar", to: "sessions#new", as: :login
  post "entrar", to: "sessions#create"
  delete "sair", to: "sessions#destroy", as: :logout

  post "primeiro-acesso/dispensa", to: "onboarding_dismissals#create", as: :onboarding_dismissal
  scope "primeiro-acesso", constraints: { step: Regexp.union(Identity::Onboarding::STEPS.keys) } do
    get ":step", to: "onboarding_steps#show", as: :onboarding_step
    patch ":step", to: "onboarding_steps#update"
  end
end
