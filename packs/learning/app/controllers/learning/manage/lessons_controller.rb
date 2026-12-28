module Learning
  module Manage
    class LessonsController < ApplicationController
      before_action :set_section

      def new
        require_frame @section.course
        @lesson = Lesson.for_form
      end

      def create
        @lesson = @section.add_lesson(token: params[:submission_token], kind: text_param(:kind), **content)
        render_blocks invalid: @lesson.errors.any?
      end

      private
        def set_section
          @section = manageable_sections.find(params[:section_id])
        end

        def content = %i[ title link external_video_author body ].index_with { text_param(it) }
    end
  end
end
