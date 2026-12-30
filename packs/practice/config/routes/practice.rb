# Os endereços ficam em português; os nomes no código, em inglês (incident_path).
scope module: :practice, format: false, constraints: { id: /\d+/ } do
  resources :incidents, path: "incidentes", only: %i[ index show ] do
    # O palpite pode mudar até domingo; o diagnóstico, depois da semana, é definitivo.
    resource :guess, path: "palpite", only: :create
    resource :diagnosis, path: "diagnostico", path_names: { new: "novo" }, only: %i[ new create ]
    resources :evidences, path: "evidencias", only: :create
  end

  # A evidência e a pista já sabem de qual incidente são.
  resources :evidences, path: "evidencias", path_names: { edit: "editar" }, only: %i[ edit update destroy ] do
    get :delete, path: "apagar", on: :member
  end
  resources :clues, path: "pistas", only: [] do
    resource :opening, path: "abertura", only: :create
  end
end
