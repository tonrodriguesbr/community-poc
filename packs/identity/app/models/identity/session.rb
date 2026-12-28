module Identity
  # Uma pessoa logada em um navegador. O cookie leva só o ID desta linha.
  class Session < ApplicationRecord
    IDLE_LIMIT = 7.days

    belongs_to :user

    # updated_at guarda o último uso.
    scope :active, -> { where(updated_at: IDLE_LIMIT.ago..) }

    delegate :profile, to: :user

    # Cada uso reinicia a contagem dos 7 dias. O que uma página faz sozinha não é uso: renew: false.
    def self.resume(id, renew: true)
      session = active.find_by(id:) if id
      session&.touch if renew
      session
    end
  end
end
