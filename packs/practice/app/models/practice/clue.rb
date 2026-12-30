module Practice
  # Uma pista de um incidente. position é o dia em que ela sai, de segunda (1) a sexta (5) da semana dele.
  class Clue < ApplicationRecord
    # Sem os métodos que o enum criaria: explain e log já existem no Rails.
    enum :kind, %w[ log metric explain code ].index_by(&:itself), validate: true, scopes: false, instance_methods: false

    belongs_to :incident

    validates :title, :body, :position, presence: true

    # As que já saíram, no fuso do app. O mesmo cálculo de released_on, no banco.
    scope :released, -> do
      joins(:incident).where("practice_incidents.published_on + (practice_clues.position - 1) <= ?", Date.current)
    end

    def released_on = incident.published_on + (position - 1)

    def released? = released_on <= Date.current
  end
end
