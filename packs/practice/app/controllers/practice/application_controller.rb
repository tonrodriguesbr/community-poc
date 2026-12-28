module Practice
  class ApplicationController < ::ApplicationController
    include Identity::Authentication

    # Tudo aqui depende do que a pessoa já fez: o navegador não pode mostrar uma página antiga.
    before_action :no_store
  end
end
