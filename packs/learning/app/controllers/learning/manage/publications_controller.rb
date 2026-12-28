module Learning
  module Manage
    # O curso no catálogo ou de volta ao rascunho.
    class PublicationsController < ApplicationController
      before_action :set_course

      def create
        @result = @course.publish(confirmed: Array(params[:section_ids]))
        render_blocks :show, invalid: @result != :published
      end

      def remove
        require_frame @course
      end

      def destroy
        @result = @course.unpublish
        render_blocks :show, invalid: @result != :draft
      end

      private
        def set_course
          @course = manageable_courses.find(params[:course_id])
        end
    end
  end
end
