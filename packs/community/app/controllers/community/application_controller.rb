module Community
  class ApplicationController < ::ApplicationController
    include Identity::Authentication

    # As conversas mudam o tempo todo, e quem saiu da conta não pode revê-las pelo botão voltar.
    before_action :no_store

    private
      # Um campo de texto do formulário. Em outro formato, como uma lista ou um arquivo, não vale.
      def text_param(name) = params[name].then { it if it.is_a?(String) }

      # Quem escreveu cada texto, por ID. Uma conta que não existe mais fica de fora.
      def authors_of(*texts) = Identity.profiles(texts.flatten.map(&:user_id).uniq).index_by(&:id)
  end
end
