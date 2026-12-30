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
    # comparison e mind_changes são nil em um grupo menor que MIN_GROUP.
    Result = Data.define(:actual_cause, :chosen_cause, :explanation, :opening_order, :comparison, :mind_changes)

    # Das pessoas que responderam, quantas escolheram cada causa e quantas abriram cada pista, por ID.
    # Só contagens: nenhum ID de pessoa sai daqui.
    Comparison = Data.define(:total, :choices, :openings)

    # Das total pessoas que deram palpite na semana, quantas terminaram com outra causa.
    MindChanges = Data.define(:total, :changed)

    # Com menos gente, as contagens e os nomes do quadro revelariam o palpite de alguém.
    MIN_GROUP = 5

    belongs_to :incident
    # O palpite atual ou o diagnóstico, e o primeiro que a pessoa deu.
    belongs_to :cause, optional: true
    belongs_to :first_cause, optional: true, class_name: "Practice::Cause"
    has_many :clue_openings

    validates :user_id, presence: true

    # Quem deu um palpite ou um diagnóstico.
    scope :answered, -> { where.not(diagnosed_at: nil) }

    delegate :title, :situation, :published_on, :this_week?, :week_over?, :revealed_on, to: :incident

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

    # A que a página inicial mostra: a do incidente desta semana, mesmo com o palpite dado. Se a semana não tem
    # um, a do mais novo que a pessoa ainda não respondeu, ou nil.
    def self.to_suggest(user_id:)
      investigations = of_each_incident(user_id:)
      investigations.find(&:this_week?) || investigations.find { !it.answered? }
    end

    # A do incidente mais novo cuja causa já saiu e que a pessoa, com o palpite dado, ainda não foi ver, ou nil.
    # Sem prazo. Quem deu o diagnóstico depois da semana viu a resposta na hora.
    def self.to_reveal(user_id:)
      answered.where(user_id:, result_seen_at: nil).joins(:incident).merge(Incident.revealed.newest_first).first
    end

    # Registra a abertura uma só vez, também depois do palpite, até a pessoa ver o resultado. Dali em diante,
    # tudo já está à vista e nada conta mais. Uma pista que ainda não saiu não existe para ninguém.
    def self.open_clue(clue_id, user_id:)
      clue = Clue.released.find(clue_id)

      locked(clue.incident, user_id:) do |investigation|
        investigation.clue_openings.find_or_create_by!(clue:) unless investigation.result_seen_at?
        true
      end
    end

    # Dá ou troca o palpite, até domingo. Se não valer, devolve a investigação com o erro e não grava nada.
    def self.guess(incident_id, user_id:, cause_id:)
      locked(Incident.published.find(incident_id), user_id:) { it.guess(cause_id) }
    end

    # Grava o diagnóstico de quem não deu palpite na semana, que vale para sempre: um segundo envio devolve o
    # primeiro. Se não valer, devolve a investigação com o erro e não grava nada.
    def self.diagnose(incident_id, user_id:, cause_id:)
      locked(Incident.published.find(incident_id), user_id:) { it.diagnose(cause_id) }
    end

    # A investigação da pessoa, criada se for a primeira ação dela, com a linha travada durante o bloco: duas
    # ações ao mesmo tempo vêm uma depois da outra. Se o bloco recusa, nem a investigação nova fica.
    def self.locked(incident, user_id:)
      investigation = nil
      transaction(requires_new: true) do
        investigation = find_or_create_by!(user_id:, incident:)
        investigation.lock!
        raise ActiveRecord::Rollback unless yield(investigation)
      end
      investigation
    end
    private_class_method :locked

    # Só dentro da trava, por Investigation.guess. diagnosed_at é o momento do primeiro palpite e não muda.
    def guess(cause_id)
      now = Time.current
      return refuse("A semana deste incidente acabou. Agora o diagnóstico é definitivo.") if week_over?(now)

      option = choose(cause_id) or return
      update!(cause_id: option.id, first_cause_id: first_cause_id || option.id, diagnosed_at: diagnosed_at || now)
    end

    # Só dentro da trava, por Investigation.diagnose. A resposta vem em seguida, então ela já conta como vista.
    def diagnose(cause_id)
      now = Time.current
      return refuse("A semana deste incidente não acabou. Dê um palpite, que dá para trocar até domingo.") unless week_over?(now)
      return true if answered?

      option = choose(cause_id) or return
      update!(cause_id: option.id, first_cause_id: option.id, diagnosed_at: now, result_seen_at: now)
    end

    # Guarda que a pessoa viu o resultado. Antes de ele existir para ela, não faz nada.
    def see_result
      return if !diagnosed? || result_seen_at?

      with_lock { update!(result_seen_at: Time.current) unless result_seen_at? }
    end

    # Deu um palpite ou um diagnóstico.
    def answered? = diagnosed_at.present?

    # Respondeu, e a semana acabou: a causa real já pode aparecer para ela.
    def diagnosed? = answered? && week_over?

    def guessed? = answered? && !week_over?

    # Em que ponto a pessoa está. A investigação só é gravada na primeira pista, no palpite ou no diagnóstico.
    def state
      return week_over? ? :diagnosed : :guessed if answered?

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

    # A causa do palpite, ou nil.
    def guessed_cause = (option_for(cause) if guessed?)

    # nil até a semana acabar e a pessoa responder.
    def result
      return unless diagnosed?

      Result.new(actual_cause: option_for(incident.actual_cause), chosen_cause: option_for(cause),
        explanation: incident.explanation, opening_order:, comparison:, mind_changes:)
    end

    # O curso para se aprofundar, ou nil. Só com o resultado, porque o assunto é uma dica, e só se estiver
    # publicado.
    def related_course
      return unless diagnosed? && incident.course_id

      Learning.courses([ incident.course_id ]).find(&:published)
    end

    private
      def refuse(message)
        errors.add(:base, message)
        false
      end

      def opening_order = clue_openings.order(:created_at, :id).pluck(:clue_id).each.with_index(1).to_h

      # A própria pessoa conta. Quem abriu pistas e não respondeu, não.
      def comparison
        answered = incident.investigations.answered
        choices = answered.group(:cause_id).count
        openings = ClueOpening.where(investigation: answered).group(:clue_id).count
        total = choices.values.sum
        return if total < MIN_GROUP

        Comparison.new(total:,
          choices: incident.causes.to_h { [ it.id, choices.fetch(it.id, 0) ] },
          openings: incident.clues.to_h { [ it.id, openings.fetch(it.id, 0) ] })
      end

      # Só de quem deu palpite na semana: o diagnóstico depois dela não muda.
      def mind_changes
        guesses = incident.investigations.where(diagnosed_at: ...incident.closes_at)
        total = guesses.count
        return if total < MIN_GROUP

        MindChanges.new(total:, changed: guesses.where("cause_id <> first_cause_id").count)
      end

      def option_for(cause) = Option.new(id: cause.id, description: cause.description)
  end
end
