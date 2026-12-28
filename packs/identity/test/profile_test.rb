require "test_helper"

class Identity::ProfileTest < ActiveSupport::TestCase
  test "the initials are of the first and the last name, in uppercase" do
    { "Maria Fernanda Albuquerque" => "MA", "Ana" => "A", "élio" => "É", "e\u0301lio  da  silva" => "E\u0301S" }.each do |name, initials|
      assert_equal initials, Identity::Profile.new(id: 1, name:, headline: nil, current_work: nil).initials
    end
  end
end
