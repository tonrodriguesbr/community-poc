module Learning
  module Manage
    # A busca de quem vai ensinar um curso novo. Só o admin escolhe.
    class InstructorsController < ApplicationController
      before_action :require_admin

      # Só o bloco com os resultados. Aberto direto, leva ao formulário.
      def index
        return redirect_to new_manage_course_path unless turbo_frame_request?

        @term = text_param(:termo).to_s.strip
        @profiles = Identity.search_profiles(@term)
      end
    end
  end
end
