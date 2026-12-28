import { Controller } from "@hotwired/stimulus"

// Escolhe quem vai ensinar um curso, entre as pessoas que a busca trouxe. Cada escolhida é uma linha com o
// campo escondido que o formulário envia, já pronta no resultado.
export default class extends Controller {
  static targets = [ "chosen", "result", "term", "status" ]

  toggle({ target }) {
    const result = target.closest("li")
    const chosen = this.rowOf(result.dataset.person)

    if (chosen) {
      chosen.remove()
    } else {
      this.chosenTarget.append(result.querySelector("template").content.cloneNode(true))
    }
    this.sync()
    this.tell(result, !chosen)
  }

  // A linha some com o botão, e o foco vai para a próxima ou, sem outra, para a busca.
  drop({ target }) {
    const row = target.closest("li")
    const next = row.nextElementSibling ?? row.previousElementSibling

    row.remove()
    this.sync()
    this.tell(row, false)
    if (next) next.querySelector("button").focus()
    else this.termTarget.focus()
  }

  // Também depois de cada busca: quem já foi escolhido aparece assim nos resultados.
  sync() {
    for (const result of this.resultTargets) {
      result.querySelector("[data-label]").textContent = this.rowOf(result.dataset.person) ? "Tirar" : "Escolher"
    }
  }

  // Para o leitor de tela: a lista muda longe do botão.
  tell(row, chosen) {
    const name = row.querySelector("[data-name]").textContent
    this.statusTarget.textContent = chosen ? `${name} vai ensinar o curso` : `${name} não vai mais ensinar o curso`
  }

  rowOf(person) {
    return this.chosenTarget.querySelector(`[data-person="${person}"]`)
  }
}
