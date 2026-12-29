import { Controller } from "@hotwired/stimulus"

const LOAD_LIMIT = 10_000 // ms

// O espaço da discussão na página da aula. Se ela falha, um aviso aparece aqui, e o que já estava à vista
// fica, com o que a pessoa escreveu. O bloco de dentro, que se atualiza sozinho, falha sem aviso: ele
// tenta de novo na próxima mudança.
export default class extends Controller {
  static targets = [ "frame", "unavailable", "removed", "arrival" ]
  static values = { url: String }

  connect() {
    this.loading = setTimeout(() => this.show(this.unavailableTarget), LOAD_LIMIT)
    this.frameTarget.src = this.urlValue
  }

  disconnect() {
    clearTimeout(this.loading)
  }

  answer({ target, detail }) {
    if (this.isOurs(target) && detail.fetchResponse.response.ok) this.hideNotices()
  }

  // Quem leva o vídeo até lá é o player, que é de outro módulo.
  seek({ params: { seconds }, currentTarget }) {
    this.dispatch("seek", { prefix: "video", target: document, detail: { seconds, videoId: currentTarget.dataset.video } })
  }

  // Sem resposta do servidor.
  fail({ target }) {
    if (this.isOurs(target)) this.show(this.unavailableTarget)
  }

  // A resposta não é a da discussão: uma página de erro. Sem isto, o Turbo a trocaria por "Content missing".
  miss(event) {
    event.preventDefault()
    if (event.target !== this.frameTarget) return

    this.show(event.detail.response.status === 404 ? this.removedTarget : this.unavailableTarget)
  }

  // A primeira vez é a página abrindo. Nas outras, o link ou botão usado saiu da tela, e o foco com ele:
  // sem devolver, quem usa o teclado recomeçaria do topo da página.
  arrive({ target }) {
    if (target !== this.frameTarget) return

    clearTimeout(this.loading)
    this.frameTarget.hidden = false
    this.hideNotices()

    const arrived = this.arrived
    this.arrived = true
    if (arrived && document.activeElement === document.body) this.focusOnArrival()
  }

  focusOnArrival() {
    const place = this.hasArrivalTarget ? this.arrivalTarget : this.element.querySelector("h2")
    place.focus()
  }

  show(notice) {
    clearTimeout(this.loading)
    this.hideNotices()
    notice.hidden = false
    // Só a mensagem de carregando: o que a discussão já mostrou fica.
    this.frameTarget.hidden = !this.arrived
  }

  hideNotices() {
    this.unavailableTarget.hidden = true
    this.removedTarget.hidden = true
  }

  // O bloco da discussão ou um formulário dele, e não o bloco de dentro nem um link pedido antes do clique.
  isOurs(target) {
    return target === this.frameTarget || target.matches("form")
  }
}
