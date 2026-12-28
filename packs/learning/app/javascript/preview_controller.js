import { Controller } from "@hotwired/stimulus"
import { LOAD_LIMIT, loadApi } from "controllers/learning/youtube"

const TYPING = 400 // ms

// Mostra o vídeo de um link antes de a aula ser salva. Que link vale quem decide é o servidor, e se o vídeo
// toca só o navegador descobre. Nada daqui impede de salvar.
export default class extends Controller {
  static targets = [ "field", "player", "unrecognized", "unplayable", "unavailable" ]
  static values = { url: String }

  connect() {
    // Com erro no campo, o servidor já disse o que há com este link.
    if (this.input.getAttribute("aria-invalid") === "true") this.shown = this.link
    else this.show()
  }

  disconnect() {
    this.clear()
    this.shown = undefined
  }

  wait() {
    clearTimeout(this.typing)
    this.typing = setTimeout(() => this.show(), TYPING)
  }

  async show() {
    clearTimeout(this.typing)
    const { link } = this
    if (link === this.shown) return

    this.clear()
    this.shown = link
    if (link === "") return

    // Vale até o link mudar ou o formulário sair da página.
    const { signal } = this.request = new AbortController()
    this.loading = setTimeout(() => this.tell(this.unavailableTarget), LOAD_LIMIT)

    try {
      const response = await fetch(`${this.urlValue}?${new URLSearchParams({ link })}`, { redirect: "manual", signal })
      if (response.type === "opaqueredirect") {
        // Depois de entrar de novo, o mesmo link pode ser tentado outra vez.
        this.clear()
        this.shown = undefined
        this.dispatch("signed-out")
      } else if (response.status === 422) {
        this.tell(this.unrecognizedTarget)
      } else if (response.ok) {
        const { id } = await response.json()
        const YT = await loadApi()
        if (!signal.aborted) this.play(YT, id)
      } else {
        this.tell(this.unavailableTarget)
      }
    } catch {
      if (!signal.aborted) this.tell(this.unavailableTarget)
    }
  }

  play(YT, videoId) {
    const frame = document.createElement("div")
    this.playerTarget.replaceChildren(frame)
    this.playerTarget.hidden = false

    this.player = new YT.Player(frame, {
      videoId,
      width: "100%",
      height: "100%",
      playerVars: { playsinline: 1 },
      events: {
        // Um vídeo que não toca também fica pronto, e o erro vem logo depois.
        onReady: () => this.tell(),
        onError: () => this.tell(this.unplayableTarget)
      }
    })
  }

  tell(message) {
    clearTimeout(this.loading)
    for (const each of [ this.unrecognizedTarget, this.unplayableTarget, this.unavailableTarget ]) each.hidden = each !== message
  }

  clear() {
    clearTimeout(this.typing)
    this.request?.abort()
    this.player?.destroy()
    this.player = undefined
    this.playerTarget.replaceChildren()
    this.playerTarget.hidden = true
    this.tell()
  }

  get input() {
    return this.fieldTarget.querySelector("input")
  }

  get link() {
    return this.input.value.trim()
  }
}
