import { Controller } from "@hotwired/stimulus"

// Quanto do vídeo grande precisa restar na tela para ele não encolher.
const LEAST_VISIBLE = 120 // px

// O vídeo pequeno e todos os avisos dele cabem em uma janela a partir desta altura.
const LEAST_HEIGHT = 640 // px

const NOTICE_MARGIN = 16 // px

// Quem lê é o servidor, para a próxima aula já abrir assim.
const HIDDEN_COOKIE = "lessons_hidden"
const YEAR = 365 * 24 * 60 * 60 // s

// O tamanho do vídeo na página da aula. O player é sempre o mesmo elemento, no mesmo lugar do HTML: só a classe
// muda, e o vídeo continua. Quem toca, salta e para é o player.
export default class extends Controller {
  static targets = [ "place", "player", "unavailable", "messages", "panel", "aside", "notice", "toggle" ]

  connect() {
    this.wide = window.matchMedia("(min-width: 1000px)")
    // O aviso de sessão aparece, e a página muda de largura, sem nenhum evento de janela.
    this.resizes = new ResizeObserver(() => this.update())
    for (const target of [ ...this.placeTargets, this.noticeTarget ]) this.resizes.observe(target)

    // Ao voltar pelo navegador, o Turbo mostra a página guardada, talvez de antes da última escolha.
    if (this.hasToggleTarget) this.hideLessons(document.cookie.includes(`${HIDDEN_COOKIE}=1`))
  }

  disconnect() {
    this.resizes.disconnect()
  }

  update() {
    // Em tela cheia, nada muda até a pessoa sair dela.
    if (!this.hasPlaceTarget || document.fullscreenElement) return

    const small = this.canShrink && this.placeTarget.getBoundingClientRect().bottom < LEAST_VISIBLE
    if (small !== this.small) this.resize(small)
    this.placeNotice()
  }

  // "Esconder aulas" e "Mostrar aulas". Se o navegador não guarda cookies, vale só nesta página.
  toggleLessons() {
    const hidden = !this.lessonsHidden
    this.hideLessons(hidden)
    document.cookie = `${HIDDEN_COOKIE}=1; path=/; samesite=lax; max-age=${hidden ? YEAR : 0}`

    window.scrollTo({ top: 0 })
    this.update()
  }

  hideLessons(hidden) {
    this.element.classList.toggle("lesson--wide", hidden)
    this.toggleTarget.textContent = hidden ? "Mostrar aulas" : "Esconder aulas"
    this.toggleTarget.ariaExpanded = !hidden
  }

  // "Voltar ao vídeo grande".
  enlarge() {
    window.scrollTo({ top: 0 })
    if (this.placeTarget.getBoundingClientRect().bottom > window.innerHeight) this.placeTarget.scrollIntoView({ block: "start" })
    this.update()
    this.playerTarget.querySelector("iframe")?.focus({ preventScroll: true })
  }

  // A página vai para longe do vídeo. Se ele não couber ao lado, tocaria fora da vista.
  leave() {
    if (!this.canShrink) this.dispatch("away")
  }

  // Os avisos do vídeo existem duas vezes: abaixo do lugar dele e no painel. Só um dos dois fica à vista, e trocar
  // de um para o outro não move a página.
  resize(small) {
    const [ from, to ] = small ? [ this.messagesTarget, this.panelTarget ] : [ this.panelTarget, this.messagesTarget ]
    const focused = from.contains(document.activeElement) && document.activeElement

    this.element.classList.toggle("lesson--small", small)
    this.panelTarget.hidden = !small
    if (!focused) return

    const same = [ ...to.querySelectorAll("button") ].find(({ dataset }) => dataset.action === focused.dataset.action)
    const next = same?.checkVisibility() ? same : this.playerTarget.querySelector("iframe")
    next?.focus({ preventScroll: true })
  }

  get lessonsHidden() {
    return this.element.classList.contains("lesson--wide")
  }

  get small() {
    return this.element.classList.contains("lesson--small")
  }

  // A lista de aulas dá o lugar ao vídeo, menos enquanto alguém a usa pelo teclado. Com ela escondida, não há coluna
  // livre: o vídeo pequeno cobriria o conteúdo.
  get canShrink() {
    return this.wide.matches && !this.lessonsHidden && window.innerHeight >= LEAST_HEIGHT &&
      this.unavailableTarget.hidden && !this.asideTarget.querySelector(":focus-visible")
  }

  // Nada pode cobrir o player: o aviso de sessão fica no pé da tela ou, se o vídeo está ali, no alto dela.
  placeNotice() {
    if (this.noticeTarget.hidden) return

    const { top, bottom } = this.playerTarget.getBoundingClientRect()
    const below = window.innerHeight - bottom
    const needed = this.noticeTarget.offsetHeight + 2 * NOTICE_MARGIN
    this.noticeTarget.classList.toggle("session-notice--top", !this.small && below < needed && top > below)
  }
}
