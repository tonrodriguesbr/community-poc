module Identity
  # Uma pessoa logada em um navegador. O cookie leva só o ID desta linha.
  class Session < ApplicationRecord
    IDLE_LIMIT = 7.days

    belongs_to :user

    # updated_at guarda o último uso.
    scope :active, -> { where(updated_at: IDLE_LIMIT.ago..) }

    delegate :profile, to: :user

    # Cada uso reinicia a contagem dos 7 dias.
    def self.resume(id)
      active.find_by(id:)&.tap(&:touch) if id
    end
  end
end
