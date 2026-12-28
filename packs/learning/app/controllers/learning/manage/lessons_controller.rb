module Learning
  module Manage
    class LessonsController < ApplicationController
      before_action :set_section, only: %i[ new create ]
      before_action :set_lesson, except: %i[ new create ]

      def new
        require_frame @section.course
        @lesson = Lesson.for_form
      end

      def create
        @lesson = @section.add_lesson(token: params[:submission_token], kind: text_param(:kind), **content)
        render_blocks invalid: @lesson.errors.any?
      end

      def edit
        require_frame @course
      end

      def update
        @lesson.revise(**content)
        render_blocks invalid: @lesson.errors.any?
      end

      def remove
        require_frame @course
        @obstacle = @course.removal_obstacle([ @lesson ])
      end

      def destroy
        @obstacle = @course.remove_lesson(@lesson)
        render_blocks invalid: @obstacle != :removed
      end

      private
        def set_section
          @section = manageable_sections.find(params[:section_id])
        end

        def set_lesson
          @lesson = Lesson.manageable_by(current_user_id).find(params[:id])
          @course = @lesson.course
        end

        def content = %i[ title link external_video_author body ].index_with { text_param(it) }
    end
  end
end
