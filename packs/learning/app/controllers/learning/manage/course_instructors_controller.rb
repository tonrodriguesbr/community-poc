module Learning
  module Manage
    # A equipe de um curso que já existe. Só o admin a muda, e o acesso muda na hora.
    class CourseInstructorsController < ApplicationController
      before_action :require_admin
      before_action { @course = manageable_courses.find(params[:course_id]) }

      # O bloco da equipe, aberto para mudar.
      def index
        require_frame @course
        @instructors = instructors_of(@course)
      end

      def create
        respond_with @course.add_instructor(params[:user_id].to_s, by: current_user_id), about: params[:user_id]
      end

      def destroy
        respond_with @course.remove_instructor(params[:id], by: current_user_id), about: params[:id]
      end

      private
        def respond_with(result, about:)
          @result = result
          @instructors = instructors_of(@course)
          # A linha da busca de onde veio o pedido, para ela mostrar o que dá para fazer agora.
          @found = Identity.profiles([ about.to_s ]).first if params[:found]
          render_blocks :update, invalid: !result.in?(%i[ added removed ])
        end
    end
  end
end
