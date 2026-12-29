# Um quadradinho por dia, da segunda-feira de 52 semanas atrás até hoje, em semanas de segunda a domingo.
# Não sabe o que está contando. counts traz uma contagem de cada fonte, { Date => Integer }, ou nil no lugar
# da que falhou.
class HeatMap
  WEEKS = 52

  # O tom, de 0 a 4, pelo número do dia.
  LEVELS = { 0 => 0, 1 => 1, 2..3 => 2, 4 => 3, 5.. => 4 }

  Day = Data.define(:date, :count) do
    def level = LEVELS.find { |range, _| range === count }.last
  end

  # Um mês e a coluna, a partir de 1, da semana em que ele começa.
  Month = Data.define(:date, :column)

  def self.period(today = Date.current) = (today.beginning_of_week - WEEKS.weeks)..today

  def initialize(period, counts)
    @period, @counts = period, counts
  end

  def days = @days ||= @period.map { |date| Day.new(date:, count: @counts.compact.sum { it.fetch(date, 0) }) }

  def months
    @period.each.with_index.filter_map { |date, index| Month.new(date:, column: index / 7 + 1) if date.day == 1 }
  end

  def total = days.sum(&:count)

  # Se todas as fontes responderam.
  def complete? = @counts.none?(&:nil?)

  # Só com todas as respostas dá para dizer que não há nada.
  def empty? = complete? && total.zero?
end
