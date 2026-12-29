import { Controller } from "@hotwired/stimulus"

const WIDTH = 320
const GAP = 8

// Quantos dias cada seta anda. As colunas são semanas, e as linhas, os dias delas.
const STEPS = { ArrowUp: -1, ArrowDown: 1, ArrowLeft: -7, ArrowRight: 7 }

// O mapa de contribuições. Um clique em um dia abre o popover abaixo dele e busca o que a pessoa fez.
export default class extends Controller {
  static targets = [ "total", "beginning", "body", "scroller", "grid", "popover", "title", "loading", "failure", "frame", "square" ]
  static values = { path: String }

  // Em tela estreita o mapa não cabe: começa nas semanas mais recentes.
  connect() {
    this.scrollerTarget.scrollLeft = this.scrollerTarget.scrollWidth
  }

  pick({ target }) {
    const square = target.closest("[data-date]")

    if (square && square === this.opened) this.close()
    else if (square) this.open(square)
  }

  // As setas levam o foco a outro dia. Com o popover aberto, ele acompanha.
  move(event) {
    const step = STEPS[event.key]
    if (!step || event.altKey || event.ctrlKey || event.metaKey || event.shiftKey) return

    event.preventDefault()
    const squares = [ ...this.gridTarget.children ]
    const next = squares[squares.indexOf(event.target) + step]
    if (!next) return

    next.focus()
    if (this.opened) this.open(next)
  }

  // O Tab para em um só quadradinho: hoje ou, depois, o último em que a pessoa esteve.
  stop({ target }) {
    this.gridTarget.querySelector('[tabindex="0"]').tabIndex = -1
    target.tabIndex = 0
  }

  open(square) {
    this.opened?.setAttribute("aria-expanded", "false")
    this.opened = square
    square.setAttribute("aria-expanded", "true")

    // O nome do quadradinho é a data e, depois dos dois pontos, a contagem.
    this.titleTarget.textContent = square.getAttribute("aria-label").split(":")[0]
    this.popoverTarget.showPopover()
    this.load(square.dataset.date)
    this.place()
  }

  // Esc, "Fechar" e um clique no mesmo dia. O foco volta para ele.
  close() {
    const square = this.opened
    this.hide()
    square?.focus()
  }

  // Um clique fora. O foco vai para onde a pessoa clicou.
  leave({ target }) {
    if (this.opened && !this.popoverTarget.contains(target) && !target.closest?.("[data-date]")) this.hide()
  }

  hide() {
    if (!this.opened) return

    this.opened.setAttribute("aria-expanded", "false")
    this.opened = null
    this.popoverTarget.hidePopover()
  }

  // Sempre de novo, também no mesmo dia: a pessoa pode ter feito algo em outra aba.
  load(date) {
    this.show(this.loadingTarget)
    this.frameTarget.replaceChildren()
    this.frameTarget.src = null
    this.frameTarget.src = this.pathValue.replace("0000-00-00", date)
  }

  loaded() {
    this.show(null)
    this.place()
  }

  // Uma página de erro ou, sem sessão, a de entrar, que ocupa a tela inteira. Sem o preventDefault, o Turbo
  // escreveria "Content missing".
  miss(event) {
    event.preventDefault()
    const { response, visit } = event.detail

    if (response.redirected) visit(response)
    else this.fail()
  }

  fail() {
    this.show(this.failureTarget)
  }

  show(message) {
    for (const each of [ this.loadingTarget, this.failureTarget ]) each.hidden = each !== message
  }

  // Abaixo do quadradinho e centrado nele, sem sair do mapa na horizontal. A posição é a da página, e não a
  // da tela, para a rolagem alcançar o fim de um dia cheio.
  place() {
    if (!this.opened) return

    const area = this.bodyTarget.getBoundingClientRect()
    const square = this.opened.getBoundingClientRect()
    const width = Math.min(WIDTH, area.width)
    const centered = square.left + (square.width - width) / 2
    const left = Math.max(area.left, Math.min(centered, area.right - width))

    Object.assign(this.popoverTarget.style, {
      width: `${width}px`, left: `${left + window.scrollX}px`, top: `${square.bottom + GAP + window.scrollY}px`
    })
  }

  // O dia como ele está agora no servidor. Corrige o quadradinho e o total, sem trocar o botão, que tem o foco.
  squareTargetConnected({ content }) {
    const current = content.querySelector("[data-date]")
    const square = this.gridTarget.querySelector(`[data-date="${current.dataset.date}"]`)
    if (!square) return

    const total = Number(this.totalTarget.textContent) + Number(current.dataset.count) - Number(square.dataset.count)
    this.totalTarget.textContent = total
    if (this.hasBeginningTarget) this.beginningTarget.hidden = total > 0
    for (const name of [ "data-count", "data-level", "aria-label", "title" ]) square.setAttribute(name, current.getAttribute(name))
  }

  // Mostra os que faltam do mesmo tipo. O foco vai para o primeiro deles, porque o botão some.
  more({ currentTarget }) {
    const rest = [ ...currentTarget.parentElement.querySelectorAll("li[hidden]") ]
    for (const item of rest) item.hidden = false
    currentTarget.remove()
    rest[0].querySelector("a")?.focus()
  }
}
