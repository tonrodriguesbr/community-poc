import { Controller } from "@hotwired/stimulus"

// Mostra no cartão o que a pessoa está respondendo no formulário ao lado. Só escreve texto, nunca
// HTML. Uma resposta que não está nesta etapa fica como o servidor a mostrou.
export default class extends Controller {
  static targets = [ "form", "line" ]

  // Depois de um erro, o formulário volta com um texto que não foi gravado.
  connect() {
    this.refresh()
  }

  refresh() {
    for (const line of this.lineTargets) {
      const fields = [ ...this.formTarget.elements ].filter(field => field.name === line.dataset.answer)
      if (fields.length === 0) continue

      const text = fields.map(answerOf).filter(Boolean).join(", ")
      const place = line.querySelector("[data-text]") ?? line
      place.textContent = text
      line.hidden = text === ""
    }
  }
}

// De um assunto marcado, o nome que a pessoa lê ao lado dele.
function answerOf(field) {
  if (field.type !== "checkbox") return field.value.trim()

  return field.checked ? field.labels[0].textContent.trim() : ""
}
