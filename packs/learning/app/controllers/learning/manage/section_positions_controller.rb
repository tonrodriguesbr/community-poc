module Learning
  module Manage
    # O lugar de um módulo no curso, com as aulas dele. A resposta traz sempre a ordem atual.
    class SectionPositionsController < ApplicationController
      def update
        section = manageable_sections.find(params[:section_id])
        @course = section.course
        result = @course.move_section(section, before: text_param(:before_id))
        render_blocks "learning/manage/sections/order", invalid: result != :moved
      end
    end
  end
end
