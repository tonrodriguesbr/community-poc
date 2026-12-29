import { Controller } from "@hotwired/stimulus"
import { clock, parseMinute } from "controllers/learning/minute"
import { LOAD_LIMIT, loadApi } from "controllers/learning/youtube"

const TYPING = 400 // ms

// Mostra o vídeo de um link antes de a aula ser salva. Que link vale quem decide é o servidor, e se o vídeo
// toca só o navegador descobre. Nada daqui impede de salvar.
//
// Com videoId, mostra esse vídeo, sem link, e quem toca a prévia pode usar o minuto em que ela está.
export default class extends Controller {
  static targets = [ "field", "player", "unrecognized", "unplayable", "unavailable", "minute", "use", "late", "end" ]
  static values = { url: String, videoId: String }

  connect() {
    if (this.hasVideoIdValue) return this.load(() => this.videoIdValue)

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

    this.load(signal => this.recognize(link, signal))
  }

  // Vale até o link mudar ou o formulário sair da página.
  async load(findId) {
    const { signal } = this.request = new AbortController()
    this.loading = setTimeout(() => this.tell(this.unavailableTarget), LOAD_LIMIT)

    try {
      const id = await findId(signal)
      if (!id) return

      const YT = await loadApi()
      if (!signal.aborted) this.play(YT, id)
    } catch {
      if (!signal.aborted) this.tell(this.unavailableTarget)
    }
  }

  // O ID do vídeo do link. Sem ele, já disse o que houve.
  async recognize(link, signal) {
    const response = await fetch(`${this.urlValue}?${new URLSearchParams({ link })}`, { redirect: "manual", signal })
    if (response.type === "opaqueredirect") {
      // Depois de entrar de novo, o mesmo link pode ser tentado outra vez.
      this.clear()
      this.shown = undefined
      this.dispatch("signed-out")
    } else if (response.status === 422) {
      this.tell(this.unrecognizedTarget)
    } else if (response.ok) {
      return (await response.json()).id
    } else {
      this.tell(this.unavailableTarget)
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
        onReady: () => {
          this.tell()
          this.offerMinute(true)
        },
        onError: () => {
          this.tell(this.unplayableTarget)
          this.offerMinute(false)
        }
      }
    })
  }

  offerMinute(playable) {
    if (!this.hasMinuteTarget) return

    this.useTarget.hidden = !playable
    this.duration = playable ? this.player.getDuration() : 0
    this.checkEnd()
  }

  useMinute() {
    this.minuteInput.value = clock(Math.floor(this.player.getCurrentTime()))
    this.checkEnd()
  }

  // Um minuto depois do fim pode ser salvo, mas o vídeo nunca chega a ele.
  checkEnd() {
    const second = parseMinute(this.minuteInput.value.trim())
    this.lateTarget.hidden = !(this.duration > 0 && second >= this.duration)
    this.endTarget.textContent = this.duration > 0 ? clock(Math.floor(this.duration)) : ""
  }

  tell(message) {
    clearTimeout(this.loading)
    const messages = [ ...this.unrecognizedTargets, ...this.unplayableTargets, ...this.unavailableTargets ]
    for (const each of messages) each.hidden = each !== message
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

  get minuteInput() {
    return this.minuteTarget.querySelector("input")
  }

  get input() {
    return this.fieldTarget.querySelector("input")
  }

  get link() {
    return this.input.value.trim()
  }
}
