import { Controller } from "@hotwired/stimulus"

// O minuto do vídeo de que a pergunta fala. Quem sabe o tempo é o player, que é de outro módulo: a página
// pergunta por um evento, e ele responde na hora. Sem player pronto, ninguém responde, e não há o que marcar.
export default class extends Controller {
  static targets = [ "second", "offer", "chosen", "label" ]

  connect() {
    this.refresh()
  }

  // O vídeo carregou, ou deixou de funcionar. O minuto já marcado fica.
  refresh() {
    this.offerTarget.hidden = this.ask().seconds === undefined
  }

  mark() {
    const { seconds, label } = this.ask()
    if (seconds === undefined) return this.refresh()

    this.secondTarget.value = seconds
    this.labelTarget.textContent = label
    this.chosenTarget.hidden = false
  }

  // O botão usado some, e o foco volta para o que marca.
  clear() {
    this.secondTarget.value = ""
    this.chosenTarget.hidden = true
    this.offerTarget.querySelector("button").focus()
  }

  ask() {
    return this.dispatch("time", { prefix: "video", target: document, detail: {} }).detail
  }
}
