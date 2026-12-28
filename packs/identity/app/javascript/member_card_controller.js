import { Controller } from "@hotwired/stimulus"

// Mostra no cartão o que a pessoa está escrevendo no formulário ao lado. Só escreve texto, nunca
// HTML. Uma resposta que não está nesta etapa fica como o servidor a mostrou.
export default class extends Controller {
  static targets = [ "form", "line" ]

  // Depois de um erro, o formulário volta com um texto que não foi gravado.
  connect() {
    this.refresh()
  }

  refresh() {
    const answers = new FormData(this.formTarget)

    for (const line of this.lineTargets) {
      const answer = answers.get(line.dataset.answer)
      if (answer === null) continue

      line.textContent = answer.trim()
      line.hidden = line.textContent === ""
    }
  }
}
