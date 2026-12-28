module Learning
  class EnrollmentsController < ApplicationController
    def create
      course = Course.visible_to(current_user_id).find(params[:course_id])
      lesson = course.start(current_user_id)

      redirect_to lesson ? lesson_path(lesson) : course_path(course), status: :see_other
    end
  end
end
