module Learning
  class Lesson < ApplicationRecord
    enum :kind, %w[ video text ].index_by(&:itself), validate: true

    belongs_to :section
    has_one :course, through: :section

    validates :title, :position, presence: true

    # Com um ID malformado, o player do YouTube nem abre nem avisa.
    validates :external_video_id, format: { with: /\A[\w-]{11}\z/ }, if: :video?
    validates :external_video_author, presence: true, if: :video?
    validates :body, presence: true, if: :text?

    # position não é única: trocar duas aulas de lugar repetiria o número por um instante.
    scope :in_course_order, -> {
      joins(:section).merge(Section.order(:position, :id)).order(:position, :id)
    }

    def summary = LessonSummary.new(id:, title:, course_id: section.course_id, video: video?)

    def video_url = "https://www.youtube.com/watch?v=#{external_video_id}"
  end
end
