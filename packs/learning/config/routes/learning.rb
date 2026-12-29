# Os endereços ficam em português; os nomes no código, em inglês (course_path, lesson_path).
scope module: :learning, format: false, constraints: { id: /\d+/ } do
  resources :courses, path: "cursos", only: %i[ index show ] do
    resource :enrollment, path: "matricula", only: :create
  end

  resources :lessons, path: "aulas", only: :show do
    resource :position, path: "posicao", only: :update
    resource :completion, path: "conclusao", only: :create
  end

  resources :decisions, path: "decisoes", only: [] do
    resource :answer, path: "resposta", controller: "decision_answers", only: :create
  end

  scope "gestao", module: :manage, as: :manage do
    resources :courses, path: "cursos", path_names: { new: "novo", edit: "editar" } do
      get :remove, path: "remover", on: :member
      resource :publication, path: "publicacao", only: %i[ create destroy ] do
        get :remove, path: "remover"
      end
      resource :archiving, path: "arquivamento", controller: "course_archivings", path_names: { new: "novo" }, only: %i[ new create ]
      resources :sections, path: "modulos", only: :create
      resources :instructors, path: "instrutores", controller: "course_instructors", only: %i[ index create destroy ]
    end
    resources :sections, path: "modulos", path_names: { edit: "editar" }, only: %i[ edit update destroy ] do
      get :remove, path: "remover", on: :member
      resource :archiving, path: "arquivamento", controller: "section_archivings", only: :create
      resource :position, path: "posicao", controller: "section_positions", only: :update
      resources :lessons, path: "aulas", path_names: { new: "nova" }, only: %i[ new create ]
    end
    resources :lessons, path: "aulas", path_names: { edit: "editar" }, only: %i[ edit update destroy ] do
      get :remove, path: "remover", on: :member
      resource :archiving, path: "arquivamento", controller: "lesson_archivings", only: %i[ create destroy ]
      resource :position, path: "posicao", controller: "lesson_positions", only: :update
      resources :decisions, path: "decisoes", path_names: { new: "nova" }, only: %i[ index new create ]
    end
    resources :decisions, path: "decisoes", path_names: { edit: "editar" }, only: %i[ edit update destroy ] do
      get :remove, path: "remover", on: :member
      resource :archiving, path: "arquivamento", controller: "decision_archivings", only: :create
    end
    resource :video, only: :show
    resources :instructors, path: "instrutores", only: :index
  end
end
