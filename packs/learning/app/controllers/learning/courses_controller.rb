module Learning
  class CoursesController < ApplicationController
    allow_unauthenticated_access

    def index
      # O destaque, o progresso e o aviso do fórum dependem de quem abre: depois de sair, o botão voltar não pode
      # mostrá-los.
      no_store

      @showcase = Showcase.new(current_user_id)
      @accessible_ids = Course.accessible_to(current_user_id).ids
    end

    def show
      # A página depende de quem abre e do progresso: o navegador não pode mostrar uma antiga.
      no_store

      @course = Course.visible_to(current_user_id).find(params[:id])
      @enrollment = @course.enrollment_of(current_user_id)
      @stage = @course.stage_for(current_user_id)
      @entry_lesson = @course.entry_lesson_for(current_user_id)
      @accessible = Learning.course_accessible?(user_id: current_user_id, course_id: @course.id)

      profiles = Identity.profiles(@course.instructor_ids).index_by(&:id)
      @instructors = profiles.values_at(*@course.instructor_ids).compact
    end
  end
end
