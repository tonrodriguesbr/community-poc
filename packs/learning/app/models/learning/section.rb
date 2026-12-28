module Learning
  # O "módulo" do curso, na tela. Module já é uma classe do Ruby.
  class Section < ApplicationRecord
    include SubmittedOnce

    belongs_to :course
    has_many :lessons, -> { order(:position, :id) }, dependent: :destroy

    normalizes :title, with: TypedText

    validates :title, presence: true, length: { maximum: 120 }
    validates :position, presence: true

    # Os módulos dos cursos que a pessoa gere.
    scope :manageable_by, ->(user_id) { where(course_id: Course.manageable_by(user_id).select(:id)) }

    # Com a trava, um módulo que outra pessoa acabou de remover não parece salvo.
    def rename(title) = with_lock { update(title:) }

    # Põe uma aula no fim do módulo, ou atualiza a que este formulário já criou. Com erro, devolve a aula sem
    # gravar. A trava no curso dá uma posição a cada aula, mesmo com duas pessoas ao mesmo tempo.
    def add_lesson(kind:, token: nil, **content)
      course.with_lock do
        reload
        Lesson.submit_once(token) do |lesson|
          lesson.section ||= self
          raise ActiveRecord::RecordNotFound unless lesson.section_id == id

          lesson.position ||= lessons.maximum(:position).to_i + 1
          lesson.assign_attributes(kind:, **content)
        end
      end
    end
  end
end
