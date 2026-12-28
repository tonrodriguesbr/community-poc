# Cria cursos para os testes. As pessoas são só IDs: Learning não conhece as contas.
module CourseFactory
  ANA = 1
  BETO = 2
  INSTRUCTOR = 10
  OTHER_INSTRUCTOR = 11
  ADMIN = 20

  private
    def build_course(title: "PostgreSQL", status: "published", instructors: [ INSTRUCTOR ], topic: nil)
      Learning::Course.new(title:, status:, topic:).tap do |course|
        instructors.each { |user_id| course.course_instructors.build(user_id:) }
      end
    end

    # sections: quantas aulas cada módulo tem.
    def create_course(sections: [ 2 ], **)
      build_course(**).tap do |course|
        course.save!
        sections.each.with_index(1) { |lessons, position| create_section(course, lessons:, position:) }
      end
    end

    def create_section(course, lessons: 0, position: 1)
      course.sections.create!(title: "Módulo #{position}", position:).tap do |section|
        lessons.times { |index| create_lesson(section, position: index + 1) }
      end
    end

    def create_lesson(section, **) = build_lesson(section, **).tap(&:save!)

    def build_lesson(section, **)
      section.lessons.build(title: "Aula", kind: "video", position: 1, external_video_id: "dQw4w9WgXcQ",
        external_video_author: "Canal", **)
    end

    def enroll(user_id, course) = course.enrollments.create!(user_id:)
end
