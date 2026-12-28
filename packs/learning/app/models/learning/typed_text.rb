module Learning
  # Limpa o que veio de um campo, para normalizes. O navegador envia cada quebra de linha como dois
  # caracteres, e a pessoa conta um. O PostgreSQL não aceita o caractere nulo.
  module TypedText
    def self.call(text) = text.delete("\0").gsub(/\r\n?/, "\n").strip
  end
end
