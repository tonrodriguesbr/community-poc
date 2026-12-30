module Practice
  # O que uma pessoa fez em um incidente, e o que ela já pode ver dele. As telas leem o caso só por
  # aqui: Incident, Clue e Cause trazem a causa real, a explicação e o conteúdo de pistas fechadas ou
  # que ainda não saíram.
  class Investigation < ApplicationRecord
    # body é nil enquanto a pista está fechada para a pessoa. De uma que ainda não saiu, só o dia: o resto é
    # nil, porque o tipo e o título já são uma dica.
    VisibleClue = Data.define(:released_on, :id, :kind, :title, :body) do
      def initialize(released_on:, id: nil, kind: nil, title: nil, body: nil) = super

      def released? = !id.nil?

      def open? = !body.nil?
    end

    # Uma causa possível, sem dizer se é a real.
    Option = Data.define(:id, :description)

    # opening_order: em que ordem a pessoa abriu as pistas, por ID ({ 12 => 1, 9 => 2 }).
    # comparison é nil enquanto ninguém mais concluiu.
    Result = Data.define(:actual_cause, :chosen_cause, :explanation, :opening_order, :comparison)

    # Das pessoas que concluíram, quantas escolheram cada causa e quantas abriram cada pista, por ID.
    # Só contagens: nenhum ID de pessoa sai daqui.
    Comparison = Data.define(:total, :choices, :openings)

    belongs_to :incident
    belongs_to :cause, optional: true
    has_many :clue_openings

    validates :user_id, presence: true

    scope :diagnosed, -> { where.not(diagnosed_at: nil) }

    delegate :title, :situation, :published_on, :this_week?, to: :incident

    # A investigação da pessoa ou, se ela não começou, uma nova que não é gravada: abrir a página
    # não conta como começar. Incidente que ainda não saiu não existe para ninguém.
    def self.of(user_id:, incident_id:)
      find_or_initialize_by(user_id:, incident: Incident.published.find(incident_id))
    end

    # O mesmo para todos os incidentes que já saíram, do mais novo para o mais antigo.
    def self.of_each_incident(user_id:)
      started = where(user_id:).index_by(&:incident_id)

      Incident.published.newest_first.map do |incident|
        (started[incident.id] || new(user_id:)).tap { it.incident = incident }
      end
    end

    # A que a página inicial mostra: a do incidente desta semana, mesmo já concluída. Se a semana não tem um,
    # a do mais novo que a pessoa ainda não concluiu, ou nil.
    def self.to_suggest(user_id:)
      investigations = of_each_incident(user_id:)
      investigations.find(&:this_week?) || investigations.find { !it.diagnosed? }
    end

    # Registra a abertura uma só vez. Uma pista que ainda não saiu não existe para ninguém. Depois do
    # diagnóstico, as que saíram já estão à vista e nada conta mais.
    # A trava é a mesma do diagnóstico: um dos dois vem primeiro.
    def self.open_clue(clue_id, user_id:)
      clue = Clue.released.find(clue_id)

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

    # Em que ponto a pessoa está. A investigação só é gravada na primeira pista ou no diagnóstico.
    def state
      return :diagnosed if diagnosed?

      persisted? ? :investigating : :not_started
    end

    # A causa escolhida, ainda sem gravar. Se não for uma deste incidente, nil e o erro.
    def choose(cause_id)
      options.find { it.id.to_s == cause_id.to_s }.tap do |option|
        errors.add(:cause, "Escolha uma causa") unless option
      end
    end

    def options = incident.causes.map { option_for(it) }

    # Uma por dia, na ordem em que saem.
    def clues
      opened = clue_openings.pluck(:clue_id)

      incident.clues.map do |clue|
        next VisibleClue.new(released_on: clue.released_on) unless clue.released?

        VisibleClue.new(released_on: clue.released_on, id: clue.id, kind: clue.kind, title: clue.title,
          body: (clue.body if diagnosed? || clue.id.in?(opened)))
      end
    end

    # nil até o diagnóstico.
    def result
      return unless diagnosed?

      Result.new(actual_cause: option_for(incident.actual_cause), chosen_cause: option_for(cause),
        explanation: incident.explanation, opening_order:, comparison:)
    end

    # O curso para se aprofundar, ou nil. Só depois do diagnóstico, porque o assunto é uma dica, e só
    # se estiver publicado.
    def related_course
      return unless diagnosed? && incident.course_id

      Learning.courses([ incident.course_id ]).find(&:published)
    end

    private
      def opening_order = clue_openings.order(:created_at, :id).pluck(:clue_id).each.with_index(1).to_h

      # A própria pessoa conta. Quem abriu pistas e não concluiu, não.
      def comparison
        diagnosed = incident.investigations.diagnosed
        choices = diagnosed.group(:cause_id).count
        openings = ClueOpening.where(investigation: diagnosed).group(:clue_id).count
        total = choices.values.sum
        return if total == 1

        Comparison.new(total:,
          choices: incident.causes.to_h { [ it.id, choices.fetch(it.id, 0) ] },
          openings: incident.clues.to_h { [ it.id, openings.fetch(it.id, 0) ] })
      end

      def option_for(cause) = Option.new(id: cause.id, description: cause.description)
  end
end
