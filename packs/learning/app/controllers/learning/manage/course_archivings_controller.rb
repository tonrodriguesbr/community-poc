module Learning
  module Manage
    # Tirar um curso do catálogo, sem tirar nada de quem já é aluno.
    class CourseArchivingsController < ApplicationController
      before_action { @course = manageable_courses.find(params[:course_id]) }

      def new
        require_frame @course
      end

      def create
        @result = @course.archive
        @stale = @result == :draft
        render_blocks "learning/manage/publications/show", invalid: @stale
      end
    end
  end
end
