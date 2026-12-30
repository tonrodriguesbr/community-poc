import { Controller } from "@hotwired/stimulus"

// Depois de publicar, editar ou apagar uma evidência, mostra onde ela está. O Turbo perde a âncora do
// redirecionamento e sobe a página ao abrir, e o foco vem depois.
export default class extends Controller {
  static values = { target: String }

  connect() {
    document.addEventListener("turbo:load", () => document.getElementById(this.targetValue)?.focus(), { once: true })
  }
}
