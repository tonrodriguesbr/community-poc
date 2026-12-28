module Identity
  # Para onde levar a pessoa depois de entrar: a página que ela pediu, ou a inicial.
  module ReturnPath
    HOME = "/"

    # Começa com uma só barra: o navegador lê // e /\ como o endereço de outro site, e ignora
    # tabulação e quebra de linha no meio deles.
    INTERNAL = %r{\A/(?![/\\])[^[:cntrl:]]*\z}

    # Fica guardado em um cookie, que tem no máximo 4 KB depois de cifrado e leva também o token
    # CSRF. A medida é a do JSON que vai para lá, porque nele um caractere como & ocupa 6 bytes.
    MAX_BYTES = 1_500

    def self.for(path)
      path = path.to_s
      path.match?(INTERNAL) && path.to_json.bytesize <= MAX_BYTES ? path : HOME
    end
  end
end
