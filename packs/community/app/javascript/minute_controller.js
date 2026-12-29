import { Controller } from "@hotwired/stimulus"

// O minuto do vídeo de que a pergunta fala. Quem sabe o tempo é o player, que é de outro módulo: a página
// pergunta por um evento, e ele responde na hora. Sem player pronto, ninguém responde, e não há o que marcar.
export default class extends Controller {
  static targets = [ "second", "video", "offer", "chosen", "label", "error" ]

  connect() {
    this.refresh()
  }

  // O vídeo carregou, ou deixou de funcionar. O minuto já marcado fica.
  refresh() {
    this.offerTarget.hidden = this.ask().seconds === undefined
  }

  mark() {
    const { seconds, label, videoId } = this.ask()
    if (seconds === undefined) return this.refresh()

    this.secondTarget.value = seconds
    this.videoTarget.value = videoId
    this.labelTarget.textContent = label
    this.chosenTarget.hidden = false
    this.hideError()
  }

  // O botão usado some, e o foco volta para o que marca.
  clear() {
    this.secondTarget.value = ""
    this.videoTarget.value = ""
    this.chosenTarget.hidden = true
    this.hideError()
    this.offerTarget.querySelector("button").focus()
  }

  // O erro era do minuto que estava marcado.
  hideError() {
    if (this.hasErrorTarget) this.errorTarget.hidden = true
  }

  ask() {
    return this.dispatch("time", { prefix: "video", target: document, detail: {} }).detail
  }
}
