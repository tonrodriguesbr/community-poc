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

    # Quem troca o tipo no meio do formulário envia também o que escreveu antes.
    before_save do
      self.body = nil unless text?
      self.external_video_id = self.external_video_author = nil unless video?
    end

    # position não é única: trocar duas aulas de lugar repetiria o número por um instante.
    scope :in_course_order, -> {
      joins(:section).merge(Section.order(:position, :id)).order(:position, :id)
    }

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
  end
end
