module Learning
  # O link de um vídeo do YouTube, como a pessoa o copia do navegador ou de "Compartilhar".
  module VideoLink
    ID = /(?<id>[\w-]{11})(?=[?&#\/]|\z)/
    FORMATS = [
      %r{\A(https?://)?((www|m)\.)?youtube\.com/watch/?\?([^#]*&)?v=#{ID}}i,
      %r{\A(https?://)?((www|m)\.)?youtube\.com/(shorts|live|embed)/#{ID}}i,
      %r{\A(https?://)?(www\.)?youtu\.be/#{ID}}i
    ]
    # Também têm 11 letras e vêm depois de /embed/, mas são de uma playlist e de um canal.
    NOT_IDS = %w[ videoseries live_stream ]

    # O ID do vídeo, ou nulo se o link não é de um.
    def self.id_from(link)
      id = FORMATS.lazy.filter_map { it.match(link.to_s.strip) }.first&.[](:id)
      id unless id.in?(NOT_IDS)
    end
  end
end
