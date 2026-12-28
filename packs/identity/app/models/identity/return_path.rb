module Identity
  # Para onde levar a pessoa depois de entrar: a página que ela pediu, ou a inicial.
  module ReturnPath
    HOME = "/"

    # Começa com uma só barra: o navegador lê // e /\ como o endereço de outro site, e ignora
    # tabulação e quebra de linha no meio deles.
    INTERNAL = %r{\A/(?![/\\])[^[:cntrl:]]*\z}

    # Fica guardado em um cookie, que tem no máximo 4 KB depois de cifrado e leva também o token
    # CSRF. Podem ser dois ao mesmo tempo: o que espera o fim do primeiro acesso e o que espera o login.
    # A medida é a do JSON que vai para lá, porque nele um caractere como & ocupa 6 bytes.
    MAX_BYTES = 750

    # Só vale guardar o que a pessoa abriu. O Turbo também pede páginas sozinho: quando o mouse passa
    # sobre um link e quando atualiza um bloco da página. Isso apagaria o endereço guardado, e o bloco
    # abriria sem a página em volta.
    def self.navigation?(request)
      request.get? && request.headers["X-Sec-Purpose"] != "prefetch" && request.headers["Turbo-Frame"].blank?
    end

    def self.for(path)
      path = path.to_s
      path.match?(INTERNAL) && path.to_json.bytesize <= MAX_BYTES ? path : HOME
    end

    # Quem cria a conta passa antes pelo primeiro acesso, e a página pedida espera na sessão com o ID
    # da pessoa: outra que entre depois no mesmo navegador não vai para lá.
    def self.keep(path, user_id:) = { "user_id" => user_id, "path" => self.for(path) }

    # Para onde ir no fim do primeiro acesso. Uma das próprias etapas não vale: a pessoa as repetiria.
    def self.after_onboarding(kept, user_id:)
      return HOME unless kept && kept["user_id"] == user_id

      path = self.for(kept["path"])
      path.start_with?("/primeiro-acesso/") ? HOME : path
    end
  end
end
