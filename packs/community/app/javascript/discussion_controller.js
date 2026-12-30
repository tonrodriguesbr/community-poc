import { Controller } from "@hotwired/stimulus"

const LOAD_LIMIT = 10_000 // ms

// O espaço da discussão na página da aula. Se ela falha, um aviso aparece aqui, e o que já estava à vista
// fica, com o que a pessoa escreveu. O bloco de dentro, que se atualiza sozinho, falha sem aviso: ele
// tenta de novo na próxima mudança.
export default class extends Controller {
  static targets = [ "frame", "unavailable", "removed", "arrival", "total", "count", "opener", "form", "closed" ]
  static values = { url: String }

  connect() {
    this.loading = setTimeout(() => this.show(this.unavailableTarget), LOAD_LIMIT)
    this.frameTarget.src = this.urlValue
  }

  disconnect() {
    clearTimeout(this.loading)
  }

  answer(event) {
    const { target, detail: { fetchResponse: { response } } } = event
    if (!this.isOurs(target) || !response.ok) return

    this.hideNotices()
    // Sem sessão, a resposta é a tela de entrar, e quem cuida dela é a página, logo depois daqui.
    if (this.hasFormTarget && target === this.formTarget) queueMicrotask(() => { if (!event.defaultPrevented) this.published = target })
  }

  // O formulário de perguntar. Ele sai da página quando a pessoa abre uma pergunta, e volta com a lista, como
  // estava: aberto ou fechado, com o texto e o minuto. Publicado, recusado ou recarregado, vale o do servidor.

  openForm() {
    this.formTarget.hidden = false
    this.showHeader()
    this.formTarget.elements.body.focus()
  }

  closeForm() {
    this.formTarget.hidden = true
    this.showHeader()
    if (this.openerTarget.hidden) this.titleElement.focus()
    else this.openerTarget.focus()
  }

  formTargetConnected(form) {
    const { draft } = this
    this.draft = undefined

    if (draft && draft !== form && form.hidden) {
      this.unused = form
      form.replaceWith(draft)
    }
    this.showHeader()
  }

  formTargetDisconnected(form) {
    if (form !== this.unused && form !== this.published) this.draft = form
    this.showHeader()
  }

  countTargetConnected() {
    this.showHeader()
  }

  countTargetDisconnected() {
    this.showHeader()
  }

  closedTargetConnected() {
    this.showHeader()
  }

  closedTargetDisconnected() {
    this.showHeader()
  }

  // O total e o botão, ao lado do título. O total muda com a lista e, com uma pergunta aberta, fica o último.
  showHeader() {
    if (this.hasCountTarget) this.totalTarget.textContent = this.countTarget.textContent
    else if (this.hasFormTarget) this.totalTarget.textContent = ""

    this.totalTarget.hidden = this.hasClosedTarget || this.totalTarget.textContent === ""
    this.openerTarget.hidden = this.hasClosedTarget || !this.hasFormTarget || !this.formTarget.hidden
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
    const place = this.hasArrivalTarget ? this.arrivalTarget : this.titleElement
    place.focus()
  }

  get titleElement() {
    return this.element.querySelector("h2")
  }

  show(notice) {
    clearTimeout(this.loading)
    this.published = undefined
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
