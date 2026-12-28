module Community
  # A lista do espaço geral: os filtros escolhidos e uma página de conversas. Recebe o que veio no
  # endereço, e o que não vale é ignorado. Só consulta o banco quando alguém lê as conversas.
  class QuestionList
    PER_PAGE = 20

    attr_reader :topic, :requested_page

    def initialize(topic: nil, unanswered: nil, page: nil)
      @topic = topic if Identity.topics.any? { it.key == topic }
      @unanswered = unanswered == "1"
      @requested_page = page.to_s.match?(/\A\d+\z/) ? [ page.to_i, 1 ].max : 1
    end

    def unanswered? = @unanswered

    def filtered? = topic.present? || unanswered?

    def questions = @questions ||= matching.by_activity.limit(PER_PAGE).offset((page - 1) * PER_PAGE).to_a

    # Depois da última página, vale a última: ela muda quando uma conversa sai do filtro.
    def page = [ requested_page, last_page ].min

    def previous_page = (page - 1 if page > 1)

    def next_page = (page + 1 if page < last_page)

    private
      def last_page = @last_page ||= [ matching.count.fdiv(PER_PAGE).ceil, 1 ].max

      def matching
        questions = topic ? Question.where(topic:) : Question.all
        unanswered? ? questions.unanswered : questions
      end
  end
end
