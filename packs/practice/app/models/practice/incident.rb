module Practice
  # Um caso de produção para investigar. A explicação e a causa real só chegam à pessoa por
  # Investigation, depois da semana dele e da resposta dela.
  class Incident < ApplicationRecord
    CAUSES = 4..6

    # Uma pista por dia, de segunda a sexta.
    CLUE_POSITIONS = 1..5

    has_many :clues, -> { order(:position) }, dependent: :destroy, inverse_of: :incident
    has_many :causes, -> { order(:position, :id) }, dependent: :destroy
    has_many :investigations

    validates :title, :situation, :explanation, :published_on, presence: true
    validates :published_on, uniqueness: true
    validate :published_on_monday, :one_clue_per_day, :enough_causes, :one_actual_cause

    # Publicado quando a segunda-feira dele já chegou, no fuso do app. Toda busca de incidente parte daqui.
    scope :published, -> { where(published_on: ..Date.current) }

    # A semana dele acabou: o mesmo que week_over?, no banco.
    scope :revealed, -> { where(published_on: ..Date.current - 7) }

    scope :newest_first, -> { order(published_on: :desc) }

    def this_week? = published_on == Date.current.beginning_of_week

    # A segunda-feira em que a causa real sai para todos.
    def revealed_on = published_on + 7

    # O instante em que a semana acaba: até ele, a resposta é um palpite.
    def closes_at = revealed_on.in_time_zone

    def week_over?(now = Time.current) = now >= closes_at

    def actual_cause = causes.find(&:actual?)

    private
      def published_on_monday
        errors.add(:published_on, "precisa ser uma segunda-feira") unless published_on.nil? || published_on.monday?
      end

      def one_clue_per_day
        return if clues.map(&:position).sort_by(&:to_i) == CLUE_POSITIONS.to_a

        errors.add(:clues, "precisam ser #{CLUE_POSITIONS.max}, uma por dia, de segunda a sexta")
      end

      def enough_causes
        errors.add(:causes, "precisam ser de #{CAUSES.min} a #{CAUSES.max}") unless CAUSES.cover?(causes.size)
      end

      def one_actual_cause
        errors.add(:causes, "precisam ter exatamente uma real") unless causes.one?(&:actual?)
      end
  end
end
