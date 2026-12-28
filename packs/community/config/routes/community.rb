scope module: :community, format: false, constraints: { id: /\d+/ } do
  resources :questions, path: "comunidade", path_names: { new: "nova" }, only: %i[ index show new create ] do
    resources :answers, path: "respostas", only: %i[ index create ]
    resource :acceptance, path: "resposta-aceita", only: %i[ update destroy ]
  end
end
