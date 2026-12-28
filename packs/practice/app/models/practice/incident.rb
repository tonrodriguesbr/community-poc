module Practice
  # Um caso de produção para investigar. A explicação e a causa real só chegam à pessoa por
  # Investigation, depois do diagnóstico.
  class Incident < ApplicationRecord
    CAUSES = 4..6

    has_many :clues, -> { order(:position, :id) }, dependent: :destroy
    has_many :causes, -> { order(:position, :id) }, dependent: :destroy
    has_many :investigations

    validates :title, :situation, :explanation, :published_on, presence: true
    validates :published_on, uniqueness: true
    validates :clues, presence: true
    validate :published_on_monday, :enough_causes, :one_actual_cause

    # Publicado quando a segunda-feira dele já chegou, no fuso do app. Toda busca de incidente e de
    # pista parte daqui.
    scope :published, -> { where(published_on: ..Date.current) }

    scope :newest_first, -> { order(published_on: :desc) }

    def this_week? = published_on == Date.current.beginning_of_week

    def actual_cause = causes.find(&:actual?)

    private
      def published_on_monday
        errors.add(:published_on, "precisa ser uma segunda-feira") unless published_on.nil? || published_on.monday?
      end

      def enough_causes
        errors.add(:causes, "precisam ser de #{CAUSES.min} a #{CAUSES.max}") unless CAUSES.cover?(causes.size)
      end

      def one_actual_cause
        errors.add(:causes, "precisam ter exatamente uma real") unless causes.one?(&:actual?)
      end
  end
end
