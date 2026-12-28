import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

const LOAD_LIMIT = 10_000 // ms

// Menos que isto é um clique na alça, e não um arrasto.
const DRAG_START = 5 // px

// Perto da borda da tela, a página rola sozinha.
const EDGE = 80 // px
const SCROLL_STEP = 12 // px por quadro

// A ordem dos módulos e das aulas no editor. A página muda na hora, e as mudanças vão ao servidor uma por vez. Se
// uma não vale, a lista volta à última ordem que o servidor confirmou, e as que esperavam atrás dela caem junto.
export default class extends Controller {
  static targets = [ "marker", "status", "changed", "failed" ]

  connect() {
    this.queue = []
    this.sending = false
  }

  disconnect() {
    this.queue = []
    this.latest = undefined
    this.release()
  }

  // Uma posição por vez

  up({ currentTarget }) {
    const item = this.itemOf(currentTarget)
    if (item.previousElementSibling) return this.move(item, item.parentElement, item.previousElementSibling, currentTarget)

    // A primeira aula de um módulo vai para o fim do de cima.
    const above = this.isLesson(item) && this.sectionOf(item).previousElementSibling
    above ? this.move(item, this.lessonsOf(above), null, currentTarget) : this.say(`${this.nameOf(item)} já é o primeiro item`)
  }

  down({ currentTarget }) {
    const item = this.itemOf(currentTarget)
    const next = item.nextElementSibling
    if (next) return this.move(item, item.parentElement, next.nextElementSibling, currentTarget)

    // A última vai para o começo do de baixo.
    const below = this.isLesson(item) && this.sectionOf(item).nextElementSibling
    if (!below) return this.say(`${this.nameOf(item)} já é o último item`)

    const lessons = this.lessonsOf(below)
    this.move(item, lessons, lessons.firstElementChild, currentTarget)
  }

  // Arrastar

  // Os eventos vêm da janela: a alça pode sair de baixo do ponteiro com a página rolando.
  grab(event) {
    if (this.drag || event.button !== 0 || !event.isPrimary) return

    // Sem selecionar o texto no caminho.
    event.preventDefault()
    const listeners = new AbortController()
    this.drag = { item: this.itemOf(event.currentTarget), pointer: event.pointerId, from: event.clientY, y: event.clientY, listeners }

    const on = (name, handler) => window.addEventListener(name, handler, { signal: listeners.signal })
    on("pointermove", ({ pointerId, clientY }) => { if (pointerId === this.drag.pointer) this.dragTo(clientY) })
    on("pointerup", ({ pointerId }) => { if (pointerId === this.drag.pointer) this.drop() })
    on("pointercancel", () => this.release())
    on("keydown", ({ key }) => { if (key === "Escape") this.release() })
  }

  dragTo(y) {
    this.drag.y = y
    if (this.drag.started || Math.abs(y - this.drag.from) < DRAG_START) return

    this.drag.started = true
    this.drag.item.classList.add("is-dragging")
    this.follow()
  }

  // A cada quadro, porque a página também rola com o ponteiro parado perto da borda.
  follow() {
    if (!this.drag?.started) return

    const { y } = this.drag
    if (y < EDGE) window.scrollBy(0, -SCROLL_STEP)
    if (y > window.innerHeight - EDGE) window.scrollBy(0, SCROLL_STEP)
    this.showPlace()
    this.drag.frame = requestAnimationFrame(() => this.follow())
  }

  drop() {
    const { item, started } = this.drag
    const place = started && this.isInOrder(item) && this.placeUnderPointer()
    this.release()
    if (place) this.move(item, place.list, place.before)
  }

  release() {
    if (!this.drag) return

    this.drag.listeners.abort()
    cancelAnimationFrame(this.drag.frame)
    this.drag.item.classList.remove("is-dragging")
    this.markerTarget.hidden = true
    this.drag = undefined
    this.settle()
  }

  // Antes do primeiro item cujo meio está abaixo do ponteiro ou, sem nenhum, no fim da lista.
  placeUnderPointer() {
    const { item, y } = this.drag
    const list = this.isLesson(item) ? this.lessonsOf(this.sectionAt(y)) : this.list
    const before = [ ...list.children ].find(each => {
      const { top, height } = each.getBoundingClientRect()
      return each !== item && y < top + height / 2
    })
    return { list, before: before ?? null }
  }

  showPlace() {
    const { list, before } = this.placeUnderPointer()
    const box = list.getBoundingClientRect()
    const last = list.lastElementChild
    const y = before ? before.getBoundingClientRect().top : last ? last.getBoundingClientRect().bottom : box.top
    const origin = this.element.getBoundingClientRect()

    Object.assign(this.markerTarget.style, { top: `${y - origin.top}px`, left: `${box.left - origin.left}px`, width: `${box.width}px` })
    this.markerTarget.hidden = false
  }

  sectionAt(y) {
    const sections = [ ...this.list.children ]
    return sections.find(section => y < section.getBoundingClientRect().bottom) ?? sections.at(-1)
  }

  // Mover e salvar

  move(item, list, before, focused) {
    if (item === before || (item.parentElement === list && item.nextElementSibling === before)) return

    if (!this.sending) this.confirmed = this.order()
    this.put(item, list, before)
    focused?.focus()
    this.say(this.placeOf(item))
    this.queue.push({
      url: item.dataset.positionUrl,
      params: { before_id: before?.dataset.id ?? "", ...(this.isLesson(item) && { section_id: this.sectionOf(item).dataset.id }) },
      order: this.order()
    })
    this.sendAll()
  }

  async sendAll() {
    if (this.sending) return

    this.sending = true
    while (this.queue.length > 0) {
      const change = this.queue.shift()
      const response = await this.send(change).catch(() => undefined)
      if (!this.element.isConnected) return

      await this.receive(response, change)
    }
    this.sending = false
    this.settle()
  }

  async receive(response, change) {
    const answered = response?.ok || response?.status === 422
    const blocks = answered && await response.text().catch(() => "")
    this.latest = blocks || this.latest

    if (response?.ok) {
      this.confirmed = change.order
      this.show()
      return
    }

    this.queue = []
    if (blocks) {
      this.show(this.changedTarget)
    } else {
      this.restore(this.confirmed)
      this.isSignedOut(response) ? this.dispatch("signed-out") : this.show(this.failedTarget)
    }
  }

  async send(change, token) {
    const meta = document.querySelector("meta[name=csrf-token]")
    if (token) meta.content = token

    const response = await fetch(change.url, {
      method: "PATCH",
      headers: { "Accept": "text/vnd.turbo-stream.html", "X-CSRF-Token": meta?.content },
      body: new URLSearchParams(change.params),
      redirect: "manual",
      keepalive: true,
      signal: AbortSignal.timeout(LOAD_LIMIT)
    })

    // Os cookies mudaram com a página aberta, e a sessão vale: vai de novo, uma vez, com o código novo.
    const newToken = response.headers.get("X-CSRF-Token")
    return newToken && !token ? this.send(change, newToken) : response
  }

  isSignedOut(response) {
    return response?.type === "opaqueredirect"
  }

  // Mostra a última ordem que o servidor mandou, também com o que outra pessoa mudou. Com outra mudança na fila,
  // a página já está à frente dela; com um item na mão, a lista não muda. Nos dois casos, espera terminar.
  settle() {
    if (!this.latest || this.sending || this.drag?.started) return

    const template = document.createElement("template")
    template.innerHTML = this.latest
    for (const stream of template.content.children) stream.dataset.order = "server"
    Turbo.renderStreamMessage(template.innerHTML)
  }

  // O Turbo espera um quadro antes de trocar os blocos. Se a pessoa moveu ou pegou outro item nesse meio-tempo,
  // fica para o próximo settle.
  keepOrder({ target: stream, detail }) {
    if (stream.dataset.order !== "server") return

    const { render } = detail
    detail.render = async element => {
      if (this.sending || this.drag?.started) return

      this.latest = undefined
      await render(element)
    }
  }

  // A página

  // Só os IDs: uma atualização da página pode recriar um item.
  order() {
    return [ ...this.list.children ].map(section => ({
      id: section.id, lessons: [ ...this.lessonsOf(section).children ].map(lesson => lesson.id)
    }))
  }

  restore(order) {
    const focused = document.activeElement
    this.arrange(this.list, order.map(({ id }) => id))
    for (const { id, lessons } of order) {
      const section = document.getElementById(id)
      if (section) this.arrange(this.lessonsOf(section), lessons)
    }
    if (document.activeElement !== focused) focused.focus()
  }

  // Move só o que está fora do lugar. O que entrou na lista depois fica no fim, e o que saiu dela não volta.
  arrange(list, ids) {
    let next = list.firstElementChild
    for (const item of ids.map(id => document.getElementById(id))) {
      if (!item || !this.isInOrder(item)) continue

      item === next ? next = next.nextElementSibling : this.put(item, list, next)
    }
  }

  // Onde existe, moveBefore não recarrega a prévia de um vídeo aberta no item.
  put(item, list, before) {
    list.moveBefore ? list.moveBefore(item, before) : list.insertBefore(item, before)
  }

  get list() {
    return this.element.querySelector("#course_sections")
  }

  lessonsOf(section) {
    return section.querySelector(":scope > ol")
  }

  itemOf(element) {
    return element.closest("li")
  }

  sectionOf(lesson) {
    return lesson.parentElement.closest("li")
  }

  isLesson(item) {
    return item.parentElement !== this.list
  }

  // Fora dela ficam as aulas arquivadas e o que já foi removido.
  isInOrder(item) {
    return item.isConnected && item.parentElement.matches("ol")
  }

  nameOf(item) {
    const title = document.getElementById(item.id.replace(/item$/, "title"))
    return `“${title?.value ?? title?.textContent ?? ""}”`
  }

  placeOf(item) {
    const siblings = [ ...item.parentElement.children ]
    const place = `${siblings.indexOf(item) + 1} de ${siblings.length}`
    return this.isLesson(item)
      ? `${this.nameOf(item)}: aula ${place} do módulo ${this.nameOf(this.sectionOf(item))}`
      : `${this.nameOf(item)}: módulo ${place}`
  }

  say(text) {
    this.statusTarget.textContent = text
  }

  show(notice) {
    for (const each of [ this.changedTarget, this.failedTarget ]) each.hidden = each !== notice
  }
}
