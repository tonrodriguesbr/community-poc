require "test_helper"

class Learning::VideoLinkTest < ActiveSupport::TestCase
  ID = "_G9wgHl-SQA"

  test "finds the video in each kind of link" do
    [ "https://www.youtube.com/watch?v=#{ID}", "youtube.com/watch?v=#{ID}", "http://m.youtube.com/watch?v=#{ID}",
      "https://www.youtube.com/watch?v=#{ID}&t=90s", "https://www.youtube.com/watch?list=PL123&v=#{ID}&index=2",
      "https://youtu.be/#{ID}", "youtu.be/#{ID}?t=12", "https://youtu.be/#{ID}?si=abc#t=1", "HTTPS://YouTu.be/#{ID}",
      "https://www.youtube.com/shorts/#{ID}", "https://youtube.com/live/#{ID}?feature=share",
      "https://www.youtube.com/embed/#{ID}/", "  https://youtu.be/#{ID}\n" ].each do |link|
      assert_equal ID, Learning::VideoLink.id_from(link), link
    end
  end

  test "refuses what is not a video of YouTube" do
    [ nil, "", " ", ID, "https://www.youtube.com", "https://www.youtube.com/playlist?list=PL12345678901",
      "https://www.youtube.com/watch?list=PL12345678901", "https://www.youtube.com/@canal", "https://www.youtube.com/channel/#{ID}",
      "https://www.youtube.com/embed/videoseries?list=PL123", "https://www.youtube.com/embed/live_stream?channel=UC123",
      "https://vimeo.com/#{ID}", "https://youtube.com.outro.com/watch?v=#{ID}", "https://outro.com/youtube.com/watch?v=#{ID}",
      "https://outroyoutube.com/watch?v=#{ID}", "https://youtube.com@outro.com/watch?v=#{ID}", "javascript:youtu.be/#{ID}",
      "https://www.youtube.com/watch?v=#{ID[0, 10]}", "https://youtu.be/#{ID}x", "https://youtu.be/#{ID[0, 10]}é",
      "https://www.youtube.com/watch?av=#{ID}", "https://www.youtube.com/watch#v=#{ID}", "https://youtu.be/#{ID} outra coisa" ].each do |link|
      assert_nil Learning::VideoLink.id_from(link), link.inspect
    end
  end
end
