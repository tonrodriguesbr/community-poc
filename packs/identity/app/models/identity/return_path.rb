module Identity
  # Para onde levar a pessoa depois de entrar: a página que ela pediu, ou a inicial.
  module ReturnPath
    HOME = "/"

    # Começa com uma só barra: o navegador lê // e /\ como o endereço de outro site, e ignora
    # tabulação e quebra de linha no meio deles.
    INTERNAL = %r{\A/(?![/\\])[^[:cntrl:]]*\z}

    # Fica guardado em um cookie, que tem no máximo 4 KB.
    MAX_LENGTH = 2_000

    def self.for(path)
      path = path.to_s
      path.length <= MAX_LENGTH && path.match?(INTERNAL) ? path : HOME
    end
  end
end
