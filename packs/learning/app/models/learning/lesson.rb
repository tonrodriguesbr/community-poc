module Learning
  class Lesson < ApplicationRecord
    include SubmittedOnce

    enum :kind, %w[ video text ].index_by(&:itself), validate: { message: "Escolha o tipo da aula" }

    belongs_to :section
    has_one :course, through: :section
    # Todas, também as arquivadas e as de um vídeo que a aula não tem mais.
    has_many :decision_points, -> { order(:video_second, :id) }, inverse_of: :lesson, dependent: :destroy

    normalizes :title, :external_video_author, with: TypedText
    normalizes :body, with: ->(body) { Markdown.clean(body) }

    validates :title, presence: true, length: { maximum: 120 }
    validates :position, presence: true

    # Com um ID malformado, o player do YouTube nem abre nem avisa.
    validates :external_video_id, if: :video?, format: {
      with: /\A[\w-]{11}\z/, message: ->(lesson, _) { lesson.link.blank? ? "Cole o link do vídeo" : "Link não reconhecido" }
    }
    validates :external_video_author, presence: true, length: { maximum: 120 }, if: :video?
    validates :body, presence: true, length: { maximum: 20_000 }, if: :text?

    validate :keep_what_was_started, on: :update

    # Quem troca o tipo no meio do formulário envia também o que escreveu antes.
    before_save do
      self.body = nil unless text?
      self.external_video_id = self.external_video_author = nil unless video?
    end

    # As aulas dos cursos que a pessoa gere.
    scope :manageable_by, ->(user_id) { where(section_id: Section.manageable_by(user_id).select(:id)) }

    scope :active, -> { where(archived_at: nil) }
    scope :archived, -> { where.not(archived_at: nil) }

    # position não é única: trocar duas aulas de lugar repetiria o número por um instante.
    scope :in_course_order, -> {
      joins(:section).merge(Section.order(:position, :id)).order(:position, :id)
    }

    # Corrige a aula. O tipo não muda, e só vale o conteúdo dele. Se alguém já a começou, ou se ela tem
    # decisões, trocar o vídeo pede a confirmação daquele vídeo: a posição de todos volta ao início, e as decisões
    # deixam de aparecer. O que foi concluído continua. A trava espera quem está gravando progresso nela neste
    # instante.
    def revise(title:, body: nil, link: nil, external_video_author: nil, confirmed_video_id: nil)
      with_lock do
        self.title = title
        text? ? self.body = body : assign_attributes(link:, external_video_author:)
        @confirmed_video_id = confirmed_video_id
        save.tap { |saved| LessonProgress.restart(self) if saved && saved_change_to_external_video_id? }
      end
    end

    # As decisões que valem agora, na ordem do vídeo.
    def current_decisions = decision_points.select(&:applies?)

    # As que valem com o vídeo gravado, e deixam de valer com o que está para ser salvo.
    def decisions_left_behind = decision_points.select { !it.archived? && it.external_video_id == external_video_id_in_database }

    # As que ninguém arquivou, mas são de um vídeo que a aula não tem mais.
    def previous_decisions = decision_points.reject { it.archived? || it.applies? }

    # Põe uma decisão no vídeo, ou atualiza a que este formulário já criou. video_id é o vídeo que a pessoa via: em
    # outro, o minuto não serve. Com erro, devolve a decisão sem gravar.
    def add_decision(minute:, video_id:, question: nil, options: nil, token: nil)
      with_lock do
        raise ActiveRecord::RecordNotFound if archived? || !video?

        DecisionPoint.submit_once(token) do |decision|
          decision.lesson ||= self
          raise ActiveRecord::RecordNotFound unless decision.lesson_id == id

          decision.external_video_id ||= video_id.to_s
          decision.write(minute:, question:, options:)
        end
      end
    end

    # Se a aula não foi salva porque falta confirmar a troca do vídeo.
    def swap_unconfirmed? = errors.of_kind?(:external_video_id, :unconfirmed_swap)

    # Fora do curso, com o progresso e as perguntas guardados.
    def archived? = archived_at.present?

    # Se vem depois da outra na ordem do curso, também quando a outra está arquivada.
    def after?(other) = (place <=> other.place).positive?

    # Trava a aula para quem vai gravar progresso nela: vários ao mesmo tempo, mas nunca junto com quem a muda.
    # Com erro se ela saiu do curso com a página do aluno aberta.
    def lock_for_progress!
      lock!("FOR SHARE")
      raise ActiveRecord::RecordNotFound, "A aula saiu do curso enquanto o aluno estava nela" if archived?
    end

    # Se algum aluno já tem progresso nela.
    def started? = LessonProgress.exists?(lesson_id: id)

    # A matrícula da pessoa no curso desta aula. Quem ensina pode ter removido a aula, e até o módulo, depois
    # de a página dela abrir.
    def enrollment_of(user_id) = (course || raise(ActiveRecord::RecordNotFound)).enrollment_of(user_id)

    # O texto da aula, em Markdown, como a tela o mostra.
    def html = Markdown.new(body).to_html

    def summary = LessonSummary.new(id:, title:, course_id: section.course_id, video: video?, external_video_id:)

    # O link do vídeo no formulário. Só o ID é guardado; com erro, volta o que a pessoa colou.
    def link = @link || (video_url if external_video_id)

    def link=(link)
      @link = link.to_s
      self.external_video_id = VideoLink.id_from(link)
    end

    def video_url = "https://www.youtube.com/watch?v=#{external_video_id}"

    protected
      def place = [ section.position, section_id, position, id ]

    private
      # O progresso é do conteúdo que o aluno viu: a posição de um vídeo não serve para outro.
      def keep_what_was_started
        if kind_changed?
          if started?
            errors.add(:kind, "Algum aluno já tem progresso nesta aula, e o tipo não pode mais mudar")
          elsif decision_points.any?
            errors.add(:kind, "Esta aula tem decisões no vídeo, e o tipo não pode mais mudar")
          end
        elsif swaps_video? && external_video_id != @confirmed_video_id
          if started?
            errors.add(:external_video_id, :unconfirmed_swap, message: "Algum aluno já começou esta aula com outro vídeo")
          elsif decisions_left_behind.any?
            errors.add(:external_video_id, :unconfirmed_swap, message: "As decisões desta aula são de outro vídeo")
          end
        end
      end

      # Um link não reconhecido já tem o próprio erro: não há o que confirmar.
      def swaps_video? = video? && external_video_id_changed? && errors[:external_video_id].empty?
  end
end
