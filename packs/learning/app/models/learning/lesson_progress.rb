module Learning
  # Onde uma pessoa está em uma aula. updated_at é o momento da última posição salva.
  class LessonProgress < ApplicationRecord
    belongs_to :lesson

    validates :user_id, presence: true

    scope :pending, -> { where(completed_at: nil) }
    scope :completed, -> { where.not(completed_at: nil) }
  end
end
