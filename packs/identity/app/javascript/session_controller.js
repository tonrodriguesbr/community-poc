import { Controller } from "@hotwired/stimulus"

// Mantém a página, com o que a pessoa está escrevendo, quando a sessão acaba. Sem isto, o Turbo
// levaria à tela de entrar depois de um envio e apagaria o bloco que se atualiza sozinho. Faz parte do
// contrato de Identity::Authentication: qualquer módulo pode usar.
export default class extends Controller {
  static targets = [ "notice" ]
  static values = { loginPath: String }

  // Cada resposta do servidor a um formulário ou a um bloco desta página.
  check(event) {
    // Um link também passa por aqui, quando o Turbo o busca antes do clique.
    if (!event.target.matches("form, turbo-frame")) return

    const { response } = event.detail.fetchResponse
    const newToken = response.headers.get("X-CSRF-Token")

    if (newToken && !this.resent) {
      event.preventDefault()
      this.resend(event.target, newToken)
      return
    }

    // Um código novo que também não vale: o navegador não guarda os cookies, e ninguém fica com sessão.
    this.resent = false
    if (newToken || this.isSignedOut(response)) {
      event.preventDefault()
      this.show()
    } else {
      this.hide()
    }
  }

  // Também para quem fala com o servidor sem formulário nem bloco, como o player.
  show() {
    this.noticeTarget.hidden = false
  }

  hide() {
    if (this.noticeTarget.hidden) return

    this.noticeTarget.hidden = true
    this.dispatch("resumed")
  }

  // O Turbo envia o código que está no meta, junto com o do formulário, e basta um deles valer.
  resend(form, token) {
    this.resent = true
    document.querySelector("meta[name=csrf-token]").content = token
    form.addEventListener("turbo:submit-end", () => requestAnimationFrame(() => form.requestSubmit()), { once: true })
  }

  isSignedOut({ redirected, url }) {
    return redirected && new URL(url).pathname === this.loginPathValue
  }
}
