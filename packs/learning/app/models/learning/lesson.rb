module Learning
  class Lesson < ApplicationRecord
    include SubmittedOnce

    enum :kind, %w[ video text ].index_by(&:itself), validate: { message: "Escolha o tipo da aula" }

    belongs_to :section
    has_one :course, through: :section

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

    # Corrige a aula. O tipo não muda, e só vale o conteúdo dele. A trava espera quem está gravando progresso
    # nela neste instante.
    def revise(title:, body: nil, link: nil, external_video_author: nil)
      with_lock do
        self.title = title
        text? ? self.body = body : assign_attributes(link:, external_video_author:)
        save
      end
    end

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

    def summary = LessonSummary.new(id:, title:, course_id: section.course_id, video: video?)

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
        return unless (kind_changed? || external_video_id_changed?) && started?

        field, name = kind_changed? ? [ :kind, "tipo" ] : [ :external_video_id, "vídeo" ]
        errors.add(field, "Algum aluno já tem progresso nesta aula, e o #{name} não pode mais mudar")
      end
  end
end
