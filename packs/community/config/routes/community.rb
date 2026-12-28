scope module: :community, format: false, constraints: { id: /\d+/ } do
  resources :questions, path: "comunidade", path_names: { new: "nova", edit: "editar" } do
    get :delete, path: "apagar", on: :member
    resources :answers, path: "respostas", path_names: { edit: "editar" }, except: %i[ show new ] do
      get :delete, path: "apagar", on: :member
    end
    resource :acceptance, path: "resposta-aceita", only: %i[ update destroy ]
  end

  resources :courses, path: "cursos", only: [] do
    resource :forum, path: "forum", only: :show do
      get :highlights, path: "destaques"
      get :waiting, path: "espera"
      get :unanswered, path: "pendentes"
    end
  end

  resources :lessons, path: "aulas", only: [] do
    resource :discussion, path: "discussao", only: %i[ show create ]
  end
end
