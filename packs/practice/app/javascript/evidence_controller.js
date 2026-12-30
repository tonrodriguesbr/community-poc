import { Controller } from "@hotwired/stimulus"

// Uma página em que a pessoa escreve ou edita uma evidência. Se o servidor falha ou não responde, tudo fica
// como está, com um aviso: o Turbo trocaria a página pela de erro, e a frase iria junto. O fim da sessão é de
// identity--session, que olha cada resposta antes.
export default class extends Controller {
  static targets = [ "form", "failed", "unavailable" ]

  check(event) {
    if (event.defaultPrevented || !event.target.matches("form")) return

    const { response } = event.detail.fetchResponse
    if (response.ok || response.status === 422) return

    event.preventDefault()
    this.fail(event)
  }

  // Também sem resposta nenhuma. Os outros formulários da página têm o próprio aviso.
  fail({ target }) {
    if (!target.matches("form")) return

    const notice = this.isEvidence(target) ? this.failedTarget : this.unavailableTarget
    notice.hidden = false
  }

  // O que fosse digitado entre o envio e a resposta sumiria quando o formulário fosse trocado. O aviso do envio
  // anterior sai.
  lock({ target }) {
    for (const notice of [ ...this.failedTargets, ...this.unavailableTargets ]) notice.hidden = true
    if (this.isEvidence(target)) target.elements.body.readOnly = true
  }

  unlock({ target }) {
    if (this.isEvidence(target)) target.elements.body.readOnly = false
  }

  isEvidence(form) {
    return this.formTargets.includes(form)
  }
}
