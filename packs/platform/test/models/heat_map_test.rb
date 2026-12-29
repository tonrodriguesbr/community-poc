require "test_helper"

class HeatMapTest < ActiveSupport::TestCase
  TUESDAY = Date.new(2026, 12, 29)
  SUNDAY = Date.new(2027, 1, 3)

  test "goes from the monday of 52 weeks ago until today" do
    assert_equal Date.new(2025, 12, 29)..TUESDAY, HeatMap.period(TUESDAY)
    assert_equal 366, map.days.size

    assert_equal Date.new(2026, 1, 5), HeatMap.period(SUNDAY + 1).first
    assert_equal 371, map(today: SUNDAY).days.size
    assert_equal SUNDAY, map(today: SUNDAY).days.last.date
  end

  test "today is the day in São Paulo" do
    travel_to(Time.utc(2026, 12, 30, 2)) { assert_equal TUESDAY, HeatMap.period.last }
    travel_to(Time.utc(2026, 12, 30, 3)) { assert_equal TUESDAY + 1, HeatMap.period.last }
  end

  test "gives each day one of five levels" do
    assert_equal [ 0, 1, 2, 2, 3, 4, 4 ], [ 0, 1, 2, 3, 4, 5, 40 ].map { HeatMap::Day.new(date: TUESDAY, count: it).level }
  end

  test "adds what each source counted in the day, and the total of the period" do
    monday = TUESDAY - 1
    days = map({ monday => 2, TUESDAY => 1 }, { monday => 3 }).days

    assert_equal [ [ TUESDAY - 2, 0 ], [ monday, 5 ], [ TUESDAY, 1 ] ], days.last(3).map { [ it.date, it.count ] }
    assert_equal 6, map({ monday => 2, TUESDAY => 1 }, { monday => 3 }).total
  end

  test "names each month in the week where it begins" do
    months = map.months

    assert_equal (1..12).to_a, months.map { it.date.month }
    assert_equal [ 1, 5, 9, 49 ], months.values_at(0, 1, 2, 11).map(&:column)
  end

  test "without the answer of every source, shows the others and never says it is empty" do
    assert map({}, {}).empty?
    assert_not map({ TUESDAY => 1 }, {}).empty?

    partial = map({ TUESDAY => 1 }, nil)
    assert_equal [ 1, false, false ], [ partial.total, partial.complete?, partial.empty? ]
    assert_not map({}, nil).empty?
  end

  private
    def map(*counts, today: TUESDAY) = HeatMap.new(HeatMap.period(today), counts)
end
