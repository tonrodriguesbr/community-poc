import { Controller } from "@hotwired/stimulus"

// Uma tela em que a pessoa escreve. Se o servidor falha ou não responde, a página fica como está, com um
// aviso: o Turbo trocaria tudo pela página de erro, e o texto iria junto. O fim da sessão é de
// identity--session, que olha cada resposta antes.
export default class extends Controller {
  static targets = [ "failed", "unavailable", "missing" ]

  check(event) {
    // Um link também passa por aqui, quando o Turbo o busca antes do clique.
    if (event.defaultPrevented || !event.target.matches("form, turbo-frame")) return

    const { response } = event.detail.fetchResponse
    if (response.ok || response.status === 422) {
      this.show()
    } else {
      event.preventDefault()
      this.show(response.status === 404 ? this.missingTarget : this.noticeFor(event.target))
    }
  }

  // Sem resposta nenhuma.
  fail({ target }) {
    if (target.matches("form, turbo-frame")) this.show(this.noticeFor(target))
  }

  // Uma resposta sem o bloco pedido. Sem isto, o Turbo escreveria "Content missing" no lugar dele.
  miss(event) {
    event.preventDefault()
    this.show(this.unavailableTarget)
  }

  // O que fosse digitado entre o envio e a resposta sumiria com o formulário.
  lock({ target }) {
    this.setReadOnly(target, true)
  }

  // O Turbo desliga o botão durante o envio, e com isso o navegador tira o foco dele.
  unlock({ target, detail: { formSubmission } }) {
    this.setReadOnly(target, false)
    if (document.activeElement === document.body) formSubmission.submitter?.focus()
  }

  // Só um envio que grava deixa a dúvida se foi salvo.
  noticeFor(target) {
    return target.matches("form:not([method=get])") ? this.failedTarget : this.unavailableTarget
  }

  show(notice) {
    for (const each of [ this.failedTarget, this.unavailableTarget, this.missingTarget ]) each.hidden = each !== notice
  }

  setReadOnly(form, readOnly) {
    for (const field of form.querySelectorAll("input, textarea")) field.readOnly = readOnly
  }
}
