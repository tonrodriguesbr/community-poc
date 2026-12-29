module Learning
  module Manage
    # As aulas de um módulo que não pode ser apagado, todas fora do curso de uma vez.
    class SectionArchivingsController < ApplicationController
      def create
        @section = manageable_sections.find(params[:section_id])
        @course = @section.course
        @result = @course.archive_section(@section, confirmed: Array(params[:lesson_ids]))
        render_blocks invalid: @result != :archived
      end
    end
  end
end
