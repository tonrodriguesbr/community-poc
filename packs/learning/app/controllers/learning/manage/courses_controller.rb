module Learning
  module Manage
    class CoursesController < ApplicationController
      before_action :require_admin, only: %i[ new create remove destroy ]

      def index
        @courses = manageable_courses.with_lessons_count.in_management_order
        @admin = Identity.admin?(current_user_id)
      end

      def show
        @course = manageable_courses.find(params[:id])
        @instructors = instructors_of(@course)
        @admin = Identity.admin?(current_user_id)
      end

      def new
        @course = Course.for_form
        @instructors = []
      end

      def create
        @course = Course.create_by(current_user_id, token: params[:submission_token],
          instructor_ids: Array(params[:instructor_ids]), **details)

        if @course.errors.empty?
          redirect_to manage_course_path(@course), status: :see_other
        else
          @instructors = instructors_of(@course)
          render :new, status: :unprocessable_content
        end
      end

      def edit
        @course = manageable_courses.find(params[:id])
        require_frame @course
      end

      def update
        @course = manageable_courses.find(params[:id])
        @course.describe(**details)
        @course.save
        render_blocks invalid: @course.errors.any?
      end

      def remove
        @course = manageable_courses.find(params[:id])
        require_frame @course
      end

      # Só rascunhos. O navegador vai para a lista, porque o editor não existe mais.
      def destroy
        @course = manageable_courses.find(params[:id])
        @result = @course.delete_draft(by: current_user_id, section_ids: Array(params[:section_ids]), lesson_ids: Array(params[:lesson_ids]))

        if @result == :deleted
          redirect_to manage_courses_path, status: :see_other
        else
          render_blocks invalid: true
        end
      end

      private
        def details = %i[ title description topic ].index_with { text_param(it) }
    end
  end
end
