module Practice
  class Clue < ApplicationRecord
    # Sem os métodos que o enum criaria: explain e log já existem no Rails.
    enum :kind, %w[ log metric explain code ].index_by(&:itself), validate: true, scopes: false, instance_methods: false

    belongs_to :incident

    validates :title, :body, :position, presence: true

    scope :published, -> { where(incident: Incident.published) }
  end
end
