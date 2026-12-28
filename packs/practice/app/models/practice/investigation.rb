module Practice
  # O que uma pessoa fez em um incidente, e o que ela já pode ver dele. As telas leem o caso só por
  # aqui: Incident, Clue e Cause trazem a causa real, a explicação e o conteúdo de pistas fechadas.
  class Investigation < ApplicationRecord
    # body é nil enquanto a pista está fechada para a pessoa.
    VisibleClue = Data.define(:id, :kind, :title, :body) do
      def open? = !body.nil?
    end

    # Uma causa possível, sem dizer se é a real.
    Option = Data.define(:id, :description)

    Result = Data.define(:actual_cause, :chosen_cause, :explanation)

    belongs_to :incident
    belongs_to :cause, optional: true
    has_many :clue_openings

    validates :user_id, presence: true

    delegate :title, :situation, to: :incident

    # A investigação da pessoa ou, se ela não começou, uma nova que não é gravada: abrir a página
    # não conta como começar. Incidente que ainda não saiu não existe para ninguém.
    def self.of(user_id:, incident_id:)
      find_or_initialize_by(user_id:, incident: Incident.published.find(incident_id))
    end

    # Registra a abertura uma só vez. Depois do diagnóstico, tudo já está à vista e nada conta mais.
    # A trava é a mesma do diagnóstico: um dos dois vem primeiro.
    def self.open_clue(clue_id, user_id:)
      clue = Clue.published.find(clue_id)

      find_or_create_by!(user_id:, incident: clue.incident).tap do |investigation|
        investigation.with_lock do
          investigation.clue_openings.find_or_create_by!(clue:) unless investigation.diagnosed?
        end
      end
    end

    # Grava o diagnóstico, que vale para sempre: um segundo envio devolve o primeiro. Sem uma causa
    # deste incidente, devolve a investigação com o erro e não grava nada.
    def self.diagnose(incident_id, user_id:, cause_id:)
      investigation = of(user_id:, incident_id:)
      return investigation if investigation.diagnosed?

      option = investigation.choose(cause_id) or return investigation

      find_or_create_by!(user_id:, incident: investigation.incident).tap do |started|
        started.with_lock do
          started.update!(cause_id: option.id, diagnosed_at: Time.current) unless started.diagnosed?
        end
      end
    end

    def diagnosed? = diagnosed_at.present?

    # A causa escolhida, ainda sem gravar. Se não for uma deste incidente, nil e o erro.
    def choose(cause_id)
      options.find { it.id.to_s == cause_id.to_s }.tap do |option|
        errors.add(:cause, "Escolha uma causa") unless option
      end
    end

    def options = incident.causes.map { option_for(it) }

    def clues
      opened = clue_openings.pluck(:clue_id)

      incident.clues.map do |clue|
        VisibleClue.new(id: clue.id, kind: clue.kind, title: clue.title,
          body: (clue.body if diagnosed? || clue.id.in?(opened)))
      end
    end

    # nil até o diagnóstico.
    def result
      return unless diagnosed?

      Result.new(actual_cause: option_for(incident.actual_cause), chosen_cause: option_for(cause),
        explanation: incident.explanation)
    end

    private
      def option_for(cause) = Option.new(id: cause.id, description: cause.description)
  end
end
