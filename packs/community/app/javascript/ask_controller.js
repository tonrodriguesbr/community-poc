import { Controller } from "@hotwired/stimulus"

const REFRESH_EVERY = 500 // ms

// "Perguntar sobre 6:34", abaixo do vídeo. Fica longe da discussão, que é quem abre o formulário. Só aparece com o
// vídeo e a discussão prontos: qualquer um dos dois pode falhar a qualquer momento.
export default class extends Controller {
  static targets = [ "label" ]
  static outlets = [ "community--discussion" ]

  connect() {
    this.refresh()
    this.timer = setInterval(() => this.refresh(), REFRESH_EVERY)
  }

  disconnect() {
    clearInterval(this.timer)
  }

  refresh() {
    const time = this.dispatch("time", { prefix: "video", target: document, detail: {} }).detail
    this.element.hidden = time.seconds === undefined || !this.discussion?.canAsk
    if (this.element.hidden || time.label === this.time?.label) return

    this.time = time
    this.labelTarget.textContent = time.label
    // Com o foco no botão, o leitor de tela diria o nome novo a cada segundo.
    if (document.activeElement !== this.element) this.element.setAttribute("aria-label", this.element.textContent.trim())
  }

  // O minuto é o que o botão mostrava no clique.
  ask() {
    this.discussion.ask(this.time)
  }

  get discussion() {
    return this.hasCommunityDiscussionOutlet ? this.communityDiscussionOutlet : undefined
  }
}
