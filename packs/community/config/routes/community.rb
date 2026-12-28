scope module: :community, format: false, constraints: { id: /\d+/ } do
  resources :questions, path: "comunidade", path_names: { new: "nova" }, only: %i[ index show new create ]
end
