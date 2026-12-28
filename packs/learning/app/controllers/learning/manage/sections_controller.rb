module Learning
  module Manage
    class SectionsController < ApplicationController
      before_action :set_section, except: :create

      def create
        @course = manageable_courses.find(params[:course_id])
        @section = @course.add_section(token: params[:submission_token], title: text_param(:title))
        render_blocks invalid: @section.errors.any?
      end

      def edit
        require_frame @course
      end

      def update
        @section.rename(text_param(:title))
        render_blocks invalid: @section.errors.any?
      end

      def remove
        require_frame @course
        @obstacle = @course.removal_obstacle(@section.lessons)
      end

      def destroy
        @obstacle = @course.remove_section(@section, confirmed: Array(params[:lesson_ids]))
        render_blocks invalid: @obstacle != :removed
      end

      private
        def set_section
          @section = manageable_sections.find(params[:id])
          @course = @section.course
        end
    end
  end
end
