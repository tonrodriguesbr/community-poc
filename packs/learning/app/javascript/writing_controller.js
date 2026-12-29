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

  // Um formulário abriu ou fechou no bloco dele, e o link usado saiu da tela com o foco. Quem abre um
  // formulário já vai para o primeiro campo, pelo autofocus. Um bloco que esvaziou devolve o foco a quem o abre.
  arrive({ target }) {
    if (document.activeElement !== document.body) return

    const next = target.querySelector("a, button") ?? this.element.querySelector(`[data-turbo-frame="${target.id}"]`)
    next?.focus()
  }

  // O que fosse digitado entre o envio e a resposta sumiria com o formulário. O foco sai do campo porque o
  // Turbo o devolveria a ele, e não ao erro ou ao que foi criado.
  lock({ target }) {
    this.setReadOnly(target, true)
    this.focused = document.activeElement
    if (target.contains(this.focused)) this.focused.blur()
  }

  // Quando a resposta não troca os blocos da página, o foco volta para onde estava.
  unlock({ target, detail: { fetchResponse } }) {
    this.setReadOnly(target, false)
    const replaces = fetchResponse?.contentType?.startsWith("text/vnd.turbo-stream")
    if (!replaces && document.activeElement === document.body) this.focused?.focus()
  }

  // Ao remover um item, quem usa o teclado continua no vizinho dele ou, sem vizinho, no que o continha.
  keepPlace({ target: stream, detail }) {
    const item = stream.action === "remove" && stream.targetElements[0]
    if (!item || !this.element.contains(item)) return

    const place = item.nextElementSibling ?? item.previousElementSibling ?? item.parentElement.closest("li, section")
    const { render } = detail
    detail.render = async element => {
      await render(element)
      if (document.activeElement === document.body) place.querySelector("[tabindex='-1'], a, input")?.focus()
    }
  }

  // Quando a lista do editor é atualizada, um bloco com um formulário aberto fica como está, e uma linha que
  // saiu dela só some se ninguém estiver escrevendo nela. As decisões abertas de uma aula também ficam.
  keepOpen(event) {
    const { target, detail: { newElement } } = event
    const isFrame = target.matches("turbo-frame")
    const holdsForm = (!newElement || isFrame) && target.querySelector(".editor-form")
    if (holdsForm || (newElement && isFrame && target.querySelector(".editor-decisions__list"))) event.preventDefault()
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
