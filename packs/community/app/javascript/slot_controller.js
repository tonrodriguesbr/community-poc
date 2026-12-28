import { Controller } from "@hotwired/stimulus"

// Um bloco da comunidade em uma tela de outro módulo. Só aparece quando chega com algo dentro: se a
// comunidade falha, a tela fica como se ele não existisse. O pedido sai daqui, e não de um src no HTML, para
// a resposta não chegar antes de alguém tratar o erro.
export default class extends Controller {
  static values = { url: String }

  connect() {
    this.element.src = this.urlValue
  }

  show({ target }) {
    if (target === this.element) this.element.hidden = this.element.childElementCount === 0
  }

  // Uma página de erro, ou a de entrar. Sem isto, o Turbo escreveria "Content missing".
  miss(event) {
    event.preventDefault()
  }
}
