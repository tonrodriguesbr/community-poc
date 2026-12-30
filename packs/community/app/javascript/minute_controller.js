import { Controller } from "@hotwired/stimulus"

// O minuto do vídeo de que a pergunta fala. Quem sabe o tempo é o player, que é de outro módulo: a página
// pergunta por um evento, e ele responde na hora. Sem player pronto, ninguém responde, e não há o que marcar.
export default class extends Controller {
  static targets = [ "second", "video", "offer", "chosen", "label", "error" ]

  connect() {
    this.refresh()
  }

  // O vídeo carregou, ou deixou de funcionar. O minuto já marcado fica, no lugar da oferta.
  refresh() {
    this.offerTarget.hidden = !this.chosenTarget.hidden || this.ask().seconds === undefined
  }

  mark() {
    const time = this.ask()
    if (time.seconds === undefined) return this.refresh()

    this.choose(time)
  }

  // O minuto que a pessoa viu em "Perguntar sobre".
  take({ detail }) {
    this.choose(detail)
  }

  choose({ seconds, label, videoId }) {
    this.secondTarget.value = seconds
    this.videoTarget.value = videoId
    this.labelTarget.textContent = label
    this.chosenTarget.hidden = false
    this.hideError()
    // O botão usado some, e o foco passa para o que desfaz.
    if (this.offerTarget.contains(document.activeElement)) this.chosenTarget.querySelector("button").focus()
    this.offerTarget.hidden = true
  }

  // O botão usado some, e o foco volta para o que marca ou, sem vídeo, para o texto.
  clear() {
    this.secondTarget.value = ""
    this.videoTarget.value = ""
    this.chosenTarget.hidden = true
    this.hideError()
    this.refresh()
    const next = this.offerTarget.hidden ? this.element.closest("form").elements.body : this.offerTarget.querySelector("button")
    next.focus()
  }

  // O erro era do minuto que estava marcado.
  hideError() {
    if (this.hasErrorTarget) this.errorTarget.hidden = true
  }

  ask() {
    return this.dispatch("time", { prefix: "video", target: document, detail: {} }).detail
  }
}
