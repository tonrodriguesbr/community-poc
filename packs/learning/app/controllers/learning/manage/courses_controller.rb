module Learning
  module Manage
    class CoursesController < ApplicationController
      before_action :require_admin, only: %i[ new create ]

      def index
        @courses = manageable_courses.with_lessons_count.in_management_order
        @admin = Identity.admin?(current_user_id)
      end

      def show
        @course = manageable_courses.find(params[:id])
        @instructors = instructors_of(@course)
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
        @instructors = instructors_of(@course)
        render_blocks invalid: @course.errors.any?
      end

      private
        def details = %i[ title description topic ].index_with { text_param(it) }

        # Na ordem em que foram escolhidos.
        def instructors_of(course)
          Identity.profiles(course.instructor_ids).index_by(&:id).values_at(*course.instructor_ids).compact
        end
    end
  end
end
