# Os endereços ficam em português; os nomes no código, em inglês (course_path, lesson_path).
scope module: :learning, format: false, constraints: { id: /\d+/ } do
  resources :courses, path: "cursos", only: %i[ index show ] do
    resource :enrollment, path: "matricula", only: :create
  end

  resources :lessons, path: "aulas", only: :show do
    resource :position, path: "posicao", only: :update
    resource :completion, path: "conclusao", only: :create
  end
end
