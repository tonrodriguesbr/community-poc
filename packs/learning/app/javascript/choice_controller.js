import { Controller } from "@hotwired/stimulus"

// A escolha em uma decisão do vídeo. A opção usada fica marcada até o servidor responder e, se a escolha não chega
// a ele, a pessoa pode tentar de novo. O fim da sessão é de identity--session, que olha cada resposta depois.
export default class extends Controller {
  static targets = [ "chosen", "option", "failed", "retry" ]

  // Uma por vez: com a primeira a caminho, o clique em outra opção não vale.
  choose(event) {
    if (this.sending) {
      event.preventDefault()
      return
    }

    this.sending = true
    this.failedTarget.hidden = true
    const { submitter } = event
    // Um novo envio, pelo botão ou pela página, repete a opção que já estava marcada.
    if (this.optionTargets.includes(submitter)) this.chosenTarget.value = submitter.value
    for (const option of this.optionTargets) option.setAttribute("aria-pressed", option.value === this.chosenTarget.value)
  }

  // O que não é uma resposta para este bloco é uma falha. Sem isto, o Turbo trocaria a página pela de erro.
  check(event) {
    const { response } = event.detail.fetchResponse
    const isBlock = response.headers.get("Content-Type")?.startsWith("text/vnd.turbo-stream")
    // Um código novo para enviar de novo, ou a tela de entrar.
    if (isBlock || response.redirected || response.headers.has("X-CSRF-Token")) return

    event.preventDefault()
    this.fail()
  }

  fail() {
    this.failedTarget.hidden = false
  }

  finish() {
    this.sending = false
    if (!this.failedTarget.hidden && document.activeElement === document.body) this.retryTarget.focus()
  }
}
