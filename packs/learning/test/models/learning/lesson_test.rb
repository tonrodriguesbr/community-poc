require "test_helper"
require_relative "../../course_factory"

class Learning::LessonTest < ActiveSupport::TestCase
  include CourseFactory

  setup { @section = create_course.sections.sole }

  test "a video requires the 11 character id of YouTube" do
    [ "dQw4w9WgXcQ", "_G9wgHlFSQA", "n9VR5-Ef9zE" ].each do |id|
      assert build_lesson(@section, external_video_id: id).valid?, id
    end

    [ nil, "", "bad", "dQw4w9WgXcQQ", "dQw4w9WgXc!", "dQw4w9WgXcQ\n", "dQw4w9WgXcé",
      "https://www.youtube.com/watch?v=dQw4w9WgXcQ", "https://youtu.be/dQw4w9WgXcQ" ].each do |id|
      assert_not build_lesson(@section, external_video_id: id).valid?, id.inspect
    end
  end

  test "a video requires the name of the channel" do
    assert_not build_lesson(@section, external_video_author: " ").valid?
  end

  test "a text requires only the text" do
    text = { kind: "text", external_video_id: nil, external_video_author: nil }

    assert build_lesson(@section, **text, body: "Leia isto.").valid?
    assert_not build_lesson(@section, **text, body: " ").valid?
  end

  test "requires a title and a known kind" do
    assert_not build_lesson(@section, title: "").valid?
    assert_not build_lesson(@section, kind: "quiz").valid?
    assert_not build_lesson(@section, kind: nil).valid?
  end

  test "the database refuses content that does not match the kind" do
    [ { external_video_id: nil }, { external_video_author: nil }, { kind: "text", body: nil } ].each do |attributes|
      assert_raises(ActiveRecord::CheckViolation) do
        Learning::Lesson.transaction(requires_new: true) do
          build_lesson(@section, **attributes).save!(validate: false)
        end
      end
    end
  end
end
