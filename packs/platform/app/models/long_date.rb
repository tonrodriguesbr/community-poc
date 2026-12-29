# Um dia por extenso: "Terça-feira, 29 de dezembro". O ano só aparece quando não é o atual.
class LongDate
  def initialize(date)
    @date = date
  end

  def to_s = I18n.l(@date, format: @date.year == Date.current.year ? :long_day : :long_day_with_year).upcase_first
end
