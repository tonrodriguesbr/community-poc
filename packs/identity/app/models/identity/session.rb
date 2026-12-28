module Identity
  # Uma pessoa logada em um navegador. O cookie leva só o ID desta linha.
  class Session < ApplicationRecord
    belongs_to :user

    delegate :profile, to: :user

    def self.resume(id) = id && find_by(id:)
  end
end
