module Learning
  module Manage
    class SectionsController < ApplicationController
      def create
        @course = manageable_courses.find(params[:course_id])
        @section = @course.add_section(token: params[:submission_token], title: text_param(:title))
        render_blocks invalid: @section.errors.any?
      end
    end
  end
end
