module Community
  # Alguém sem acesso ao curso pediu algo de uma pergunta de aula.
  class NoAccess < StandardError
    attr_reader :course_id

    # A regra de acesso é uma só, e é de Learning.
    def self.check(user_id:, course_id:)
      raise new(course_id) unless Learning.course_accessible?(user_id:, course_id:)
    end

    def initialize(course_id)
      @course_id = course_id
      super("no access to course #{course_id}")
    end
  end
end
