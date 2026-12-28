module Learning
  module Manage
    # Diz que vídeo é o de um link, para a prévia no formulário da aula.
    class VideosController < ApplicationController
      def show
        id = VideoLink.id_from(text_param(:link))
        id ? render(json: { id: }) : head(:unprocessable_content)
      end
    end
  end
end
