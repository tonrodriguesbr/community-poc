module Learning
  # Ser instrutor é um vínculo com o curso, não um papel da conta.
  class CourseInstructor < ApplicationRecord
    belongs_to :course

    validates :user_id, presence: true
  end
end
