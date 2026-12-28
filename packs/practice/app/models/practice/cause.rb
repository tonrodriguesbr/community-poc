module Practice
  # Uma das causas possíveis de um incidente. Só uma é a real (actual).
  class Cause < ApplicationRecord
    belongs_to :incident

    validates :description, :position, presence: true
  end
end
