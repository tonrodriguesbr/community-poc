require "test_helper"

class LongDateTest < ActiveSupport::TestCase
  setup { travel_to Time.zone.local(2026, 12, 29, 10) }

  test "writes the day of the week, the day and the month" do
    assert_equal "Terça-feira, 29 de dezembro", LongDate.new(Date.new(2026, 12, 29)).to_s
    assert_equal "Domingo, 1 de março", LongDate.new(Date.new(2026, 3, 1)).to_s
  end

  test "tells the year of a day of another year" do
    assert_equal "Segunda-feira, 29 de dezembro de 2025", LongDate.new(Date.new(2025, 12, 29)).to_s
  end

  test "today is the day in São Paulo, until midnight" do
    travel_to Time.utc(2026, 12, 30, 2)
    assert_equal "Terça-feira, 29 de dezembro", LongDate.new(Date.current).to_s

    travel_to Time.utc(2026, 12, 30, 3)
    assert_equal "Quarta-feira, 30 de dezembro", LongDate.new(Date.current).to_s
  end
end
