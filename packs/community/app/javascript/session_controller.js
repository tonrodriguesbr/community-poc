import { Controller } from "@hotwired/stimulus"

// Mantém a página, com o que a pessoa está escrevendo, quando a sessão acaba. Sem isto, o Turbo
// levaria à tela de entrar depois de um envio e apagaria o bloco que se atualiza sozinho.
export default class extends Controller {
  static targets = [ "notice" ]
  static values = { loginPath: String }

  // Cada resposta do servidor a um formulário ou a um bloco desta página.
  check(event) {
    // Um link também passa por aqui, quando o Turbo o busca antes do clique.
    if (!event.target.matches("form, turbo-frame")) return

    if (this.isSignedOut(event.detail.fetchResponse.response)) {
      event.preventDefault()
      this.noticeTarget.hidden = false
    } else if (!this.noticeTarget.hidden) {
      this.noticeTarget.hidden = true
      this.dispatch("resumed")
    }
  }

  isSignedOut({ redirected, url }) {
    return redirected && new URL(url).pathname === this.loginPathValue
  }
}
