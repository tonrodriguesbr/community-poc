module Learning
  # Uma decisão no vídeo: ele para neste segundo, e a pessoa escolhe uma opção antes de ouvir a resposta. É de um
  # vídeo, e só vale enquanto a aula tem aquele.
  class DecisionPoint < ApplicationRecord
    include SubmittedOnce

    # Como as pessoas se dividiram, só com contagens. chosen_option_id é nulo para quem vê sem ter respondido.
    Division = Data.define(:chosen_option_id, :counts, :total) do
      def chose?(option) = option.id == chosen_option_id

      def count(option) = counts.fetch(option.id, 0)

      # Só a própria pessoa respondeu: ainda não há com quem comparar.
      def alone? = chosen_option_id.present? && total == 1
    end

    # 12:34 ou, a partir de uma hora, 1:02:30.
    MINUTE = /\A(\d{1,2}:[0-5]\d|\d{1,3}):[0-5]\d\z/

    belongs_to :lesson
    has_many :options, -> { order(:position, :id) }, class_name: "Learning::DecisionOption", dependent: :destroy, autosave: true
    # Sem dependent: com respostas, a decisão não é apagada, e a chave estrangeira garante isso.
    has_many :answers, class_name: "Learning::DecisionAnswer"

    normalizes :question, with: TypedText

    validates :video_second, inclusion: { in: 1..LessonProgress::POSITIONS.max, message: "Escreva o minuto como 12:34" }
    validates :question, presence: true, length: { maximum: 300 }
    validate :offer_different_options
    validate :find_minute_free
    validate :keep_what_was_answered
    validate :keep_what_was_archived, :belong_to_current_video, unless: :archived_at_changed?

    scope :active, -> { where(archived_at: nil) }

    # As das aulas que a pessoa gere. Uma aula arquivada ou de texto não mostra decisões.
    scope :manageable_by, ->(user_id) { where(lesson_id: Lesson.manageable_by(user_id).active.video.select(:id)) }

    # O segundo de um minuto digitado, ou nulo se não é um.
    def self.parse_minute(text)
      text = text.to_s.strip
      text.split(":").reduce(0) { |total, part| total * 60 + part.to_i } if text.match?(MINUTE)
    end

    # O minuto no formulário. Com erro, volta o que a pessoa escreveu.
    def minute = @minute || (Learning.minute(video_second) if video_second)

    def minute=(text)
      @minute = text.to_s
      self.video_second = self.class.parse_minute(text)
    end

    # O texto das opções no formulário, também as que a pessoa deixou em branco.
    def typed_options = @typed_options || options.map(&:body)

    # Preenche com o que veio do formulário. Se alguém já respondeu, só o minuto muda: a pergunta e as opções ficam
    # como as pessoas as leram, e mandar outras impede de salvar. Chame com a decisão travada.
    def write(minute:, question: nil, options: nil)
      self.minute = minute
      bodies = Array(options).map { TypedText.call(it) }.compact_blank

      if answered?
        sent = [ TypedText.call(question.to_s), bodies ]
        @refused_text = (question || options) && sent != [ self.question, self.options.map(&:body) ]
      else
        @typed_options = options
        self.question = question
        offer(bodies)
      end
    end

    # Corrige a decisão, com as regras de write. Devolve se foi salva.
    def revise(**content)
      locked do
        write(**content)
        save
      end
    end

    # Apaga a decisão. Devolve :removed, :answered, se alguém já respondeu, ou :archived, se ela já saiu da aula.
    def remove
      locked do
        next :archived if archived?
        next :answered if answered?

        destroy!
        :removed
      end
    end

    # Tira da aula uma decisão que alguém já respondeu, sem apagar as respostas. Devolve :archived, também se já
    # estava, ou :not_answered, se ela pode ser removida.
    def archive
      locked do
        next :archived if archived?
        next :not_answered unless answered?

        update!(archived_at: Time.current)
        :archived
      end
    end

    def archived? = archived_at.present?

    def answered? = persisted? && answers.exists?

    # Se os alunos a veem: não saiu da aula, que ainda tem o mesmo vídeo.
    def applies? = !archived? && external_video_id == lesson.external_video_id

    # Grava a escolha de quem é matriculado e conta a aula como começada. seen é o fingerprint da página da pessoa:
    # um voto não pode ir para uma pergunta que ela não leu. A trava espera quem a muda neste instante.
    #
    # Devolve :answered, também se a pessoa já tinha respondido, e vale a primeira escolha; :forbidden; :changed,
    # se o texto é outro; ou :invalid, sem uma opção dela. Com erro se a decisão não vale mais.
    def answer(user_id:, option_id:, seen:)
      return :forbidden unless lesson.enrollment_of(user_id)

      transaction do
        lesson.lock_for_progress!
        lock!("FOR SHARE")
        raise ActiveRecord::RecordNotFound, "A decisão saiu da aula enquanto o aluno estava nela" unless applies?
        next :answered if answers.exists?(user_id:)
        next :changed unless seen == fingerprint

        option = options.find { it.id.to_s == option_id.to_s } or next :invalid
        LessonProgress.start(user_id:, lesson:)
        answers.create_with(decision_option: option).create_or_find_by!(user_id:)
        :answered
      end
    end

    # Como as pessoas se dividiram, ou nulo para quem ainda não pode saber: só vê quem já respondeu, ou quem gere o
    # curso e não é matriculado, que não responde.
    def division_for(user_id)
      chosen_option_id = answers.where(user_id:).pick(:decision_option_id)
      return unless chosen_option_id || watched_over_by?(user_id)

      counts = answers.group(:decision_option_id).count
      Division.new(chosen_option_id:, counts:, total: counts.values.sum)
    end

    # Resume a pergunta e as opções. O minuto fica de fora: mudar só ele não muda o que a pessoa leu.
    def fingerprint = Digest::SHA256.hexdigest([ question, options.map { [ it.id, it.body ] } ].to_json)

    private
      # A aula antes da decisão, como quem responde. Com erro se outra pessoa já apagou uma das duas.
      def locked
        lesson.with_lock do
          lock!
          yield
        end
      end

      def watched_over_by?(user_id) = lesson.enrollment_of(user_id).nil? && lesson.course.looks_after?(user_id)

      # Aproveita as linhas que já existem, na ordem.
      def offer(bodies)
        current = options.to_a
        bodies.each.with_index(1) { |body, position| (current[position - 1] || options.build).assign_attributes(body:, position:) }
        current.drop(bodies.size).each(&:mark_for_destruction)
      end

      def offer_different_options
        bodies = options.reject(&:marked_for_destruction?).map { it.body.to_s.squish.downcase }

        if !bodies.size.between?(2, 4)
          errors.add(:options, "Escreva de 2 a 4 opções")
        elsif bodies.uniq.size < bodies.size
          errors.add(:options, "Há duas opções iguais")
        end
      end

      # O índice único garante o mesmo no banco. Com a aula travada, ninguém ocupa o segundo depois daqui.
      def find_minute_free
        return if archived? || errors.include?(:video_second)

        taken = self.class.active.where(lesson_id:, external_video_id:, video_second:).where.not(id:).exists?
        errors.add(:video_second, "Já existe uma decisão em #{Learning.minute(video_second)}") if taken
      end

      def keep_what_was_answered
        errors.add(:base, :answered, message: "Alguém já respondeu a esta decisão") if @refused_text && !archived?
      end

      def keep_what_was_archived
        errors.add(:base, :archived, message: "Esta decisão foi arquivada") if archived?
      end

      def belong_to_current_video
        return if lesson.nil? || external_video_id == lesson.external_video_id

        errors.add(:base, :video_changed, message: "O vídeo desta aula mudou")
      end
  end
end
