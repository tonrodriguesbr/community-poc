module Community
  # Uma conversa do espaço geral, que tem assunto, ou uma pergunta de aula, que tem aula e curso.
  class Question < ApplicationRecord
    include Written

    # Da mais antiga para a mais nova. O banco as apaga junto com a conversa.
    has_many :answers, -> { order(:created_at, :id) }
    belongs_to :accepted_answer, class_name: "Community::Answer", optional: true

    # Só vêm preenchidos na lista.
    attribute :answers_count, :integer
    attribute :last_activity_at, :datetime

    # O maior minuto que uma aula guarda: 24 horas, em segundos.
    LAST_SECOND = 24.hours.to_i

    VIDEO_CHANGED = "O vídeo desta aula mudou. Tire o minuto ou abra a aula de novo"

    validates :topic, inclusion: { in: Identity.topics.map(&:key), message: "Escolha um assunto" }, if: :general?
    validates :video_second, allow_nil: true,
      numericality: { only_integer: true, in: 0..LAST_SECOND, message: "Marque o minuto de novo" }

    ACTIVITY = <<~SQL
      LEFT JOIN LATERAL (
        SELECT COUNT(*) AS answers_count, MAX(created_at) AS last_answer_at
        FROM community_answers WHERE question_id = community_questions.id
      ) activity ON TRUE
    SQL

    # Da atividade mais recente para a mais antiga: a última resposta ou, sem nenhuma, o começo da conversa.
    scope :by_activity, -> {
      joins(ACTIVITY)
        .select("community_questions.*", "activity.answers_count",
          "COALESCE(activity.last_answer_at, community_questions.created_at) AS last_activity_at")
        .order("last_activity_at DESC", id: :desc)
    }

    scope :general, -> { where(lesson_id: nil) }

    # Sem nenhuma resposta, nem de quem começou a conversa.
    scope :unanswered, -> { where.missing(:answers) }

    # Grava a conversa ou, se a pessoa já publicou este texto neste assunto, devolve a que existe. O
    # índice único resolve dois envios ao mesmo tempo. Com erro, devolve a conversa sem gravar.
    def self.publish(user_id:, topic:, body:) = create_or_find_by(user_id:, topic:, body:)

    # O mesmo para uma pergunta de aula, onde o lugar é a aula e o minuto. O curso vem da aula, e não de
    # quem pede. video_second chega como texto: o que não é um número inteiro é recusado, e não corrigido.
    # external_video_id é o vídeo da página em que o minuto foi marcado, que pode não ser mais o da aula.
    def self.ask(user_id:, lesson_id:, body:, video_second: nil, external_video_id: nil)
      lesson = Learning.lessons([ lesson_id ]).first or raise ActiveRecord::RecordNotFound
      NoAccess.check(user_id:, course_id: lesson.course_id)

      asked = { user_id:, body:, lesson_id: lesson.id, course_id: lesson.course_id }
      return create_or_find_by(asked.merge(video_second: nil, external_video_id: nil)) if video_second.blank?

      asked.merge!(video_second: video_second.to_s, external_video_id: external_video_id.to_s)
      return create_or_find_by(asked) if lesson.video && lesson.external_video_id == external_video_id

      new(asked).tap do |question|
        question.validate
        question.errors.add(:video_second, lesson.video ? VIDEO_CHANGED : "Esta aula não tem vídeo")
      end
    end

    # A conversa com esse ID, para esta pessoa. Todo pedido de fora passa por aqui.
    def self.find_for(user_id, id) = find(id).tap { it.require_access(user_id) }

    # Marca a resposta que resolveu, no lugar da que estava marcada. Pode ser da própria pessoa. A trava
    # faz quem apaga a conversa ou a resposta vir antes ou depois, e aí ela não existe mais.
    def accept(answer_id, user_id:)
      require_author(user_id)
      with_lock { update!(accepted_answer: answers.find(answer_id)) }
    rescue ActiveRecord::InvalidForeignKey
      raise ActiveRecord::RecordNotFound
    end

    def undo_acceptance(user_id:)
      require_author(user_id)
      with_lock { update!(accepted_answer: nil) }
    end

    def general? = lesson_id.nil?

    # Se a pessoa ensina no curso desta pergunta, agora. No espaço geral, ninguém aparece como instrutor.
    def instructor?(user_id) = !general? && Learning.instructor_ids(course_id).include?(user_id)

    # O espaço geral é de todos os membros. A pergunta de aula é só de quem tem acesso ao curso, também
    # para quem a escreveu.
    def require_access(user_id)
      NoAccess.check(user_id:, course_id:) unless general?
    end

    # Se o minuto é do vídeo que a aula tem agora. Quem ensina pode tê-lo trocado depois da pergunta.
    def minute_in?(lesson) = external_video_id.present? && external_video_id == lesson.external_video_id

    # Só o texto de uma pergunta de aula muda. A aula e o minuto ficam: as respostas falam daquele trecho.
    def edit(user_id:, **changes) = super(user_id:, **(general? ? changes : changes.slice(:body)))

    def solved? = accepted_answer_id.present?

    def topic_name = Identity.topics.find { it.key == topic }.name

    # A parte da página com a conversa e as respostas.
    def block_id = "conversation_#{id}"

    # O canal de quem está com a lista de perguntas da aula aberta.
    def self.lesson_stream(lesson_id) = "community_lesson_#{lesson_id}"

    # Avisa as páginas com a conversa aberta, e as com a lista da aula, de que esse bloco mudou. Só o ID
    # dele passa pelo canal: cada navegador busca o conteúdo com a própria sessão. O que foi gravado vale
    # mesmo que o aviso falhe.
    def signal_change
      [ self, (self.class.lesson_stream(lesson_id) unless general?) ].compact.each do |stream|
        Turbo::StreamsChannel.broadcast_stream_to(stream, content: block_id)
      end
    rescue => error
      Rails.logger.error "Community could not signal #{block_id}: #{error.class}: #{error.message}"
    end
  end
end
