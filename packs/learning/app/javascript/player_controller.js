import { Controller } from "@hotwired/stimulus"

const API_URL = "https://www.youtube.com/iframe_api"

const SAVE_EVERY = 10_000 // ms

// Com start no último segundo, o player não toca nem avisa que terminou.
const END_MARGIN = 2 // s

// O script do YouTube é um só para o app inteiro, e avisa que está pronto por uma função global.
let api

function loadApi() {
  api ??= new Promise((resolve, reject) => {
    window.onYouTubeIframeAPIReady = () => resolve(window.YT)

    const script = document.createElement("script")
    script.src = API_URL
    script.onerror = () => {
      // Esquece a falha, para a próxima aula aberta tentar de novo.
      api = undefined
      script.remove()
      reject(new Error("YouTube API not loaded"))
    }
    document.head.append(script)
  })

  return api
}

// Toca o vídeo a partir do ponto salvo e envia a posição enquanto a pessoa assiste. O que gravar
// é decisão do servidor. Uma falha no envio nunca chega ao player.
export default class extends Controller {
  static targets = [ "frame", "resumed", "signedOut" ]
  // Sem saveUrl, nada é enviado: quem ensina e não é matriculado só assiste.
  static values = { videoId: String, start: Number, saveUrl: String }

  async connect() {
    // A última posição que o servidor confirmou.
    this.known = this.startValue

    const YT = await loadApi()
    // A pessoa pode ter saído enquanto o script carregava.
    if (!this.element.isConnected) return

    this.states = YT.PlayerState
    this.player = new YT.Player(this.frameTarget, {
      videoId: this.videoIdValue,
      width: "100%",
      height: "100%",
      playerVars: { playsinline: 1, start: this.startValue },
      events: { onStateChange: ({ data }) => this.changeState(data) }
    })
  }

  disconnect() {
    this.leave()
    clearInterval(this.timer)
    this.player?.destroy()
    this.player = undefined
    this.started = false
  }

  // Volta do bfcache com a página inteira como estava, talvez já ultrapassada por outro aparelho.
  restore({ persisted }) {
    if (persisted) window.location.reload()
  }

  // Um envio por vez: dois juntos poderiam chegar fora de ordem.
  async save() {
    if (this.saving) {
      this.saveAgain = true
      return
    }

    const seconds = this.position
    if (!this.canSave(seconds)) return

    this.saving = true
    this.sending = seconds
    try {
      await this.receive(await this.send(seconds, this.known, AbortSignal.timeout(SAVE_EVERY)), seconds)
    } catch {
      // Sem resposta do servidor. O próximo ciclo envia a posição daquele momento.
    }
    this.saving = false

    if (this.saveAgain) {
      this.saveAgain = false
      this.save()
    }
  }

  // Não dá para esperar a resposta: a página vai embora, e keepalive faz o envio terminar sem ela.
  leave() {
    const seconds = this.position
    if (!this.canSave(seconds)) return

    this.send(seconds, this.saving ? this.sending : this.known).catch(() => {})
    this.known = seconds
  }

  changeState(state) {
    // Antes de tocar, o player passa pelo tempo 0. Salvar ali apagaria o ponto onde a pessoa parou.
    if (state === this.states.PLAYING && !this.started) {
      this.started = true
      this.timer = setInterval(() => this.save(), SAVE_EVERY)
    }
    if (!this.started) return

    if (state === this.states.PLAYING) this.ended = false
    if (state === this.states.PAUSED) this.save()
    if (state === this.states.ENDED) {
      this.ended = true
      this.save()
    }
  }

  // Em que segundo a pessoa está, ou undefined quando ainda não dá para saber.
  get position() {
    if (!this.started) return
    // Quem terminou recomeça do início.
    if (this.ended) return 0

    const time = this.player.getCurrentTime()
    if (this.jump) {
      const arrived = Math.abs(time - this.jump.to) < 5 || Date.now() > this.jump.deadline
      if (!arrived) return
      this.jump = undefined
    }

    const duration = this.player.getDuration()
    return Math.max(0, Math.floor(duration > 0 ? Math.min(time, duration - END_MARGIN) : time))
  }

  canSave(seconds) {
    return this.hasSaveUrlValue && seconds !== undefined && seconds !== this.known
  }

  send(seconds, from, signal) {
    return fetch(this.saveUrlValue, {
      method: "PATCH",
      headers: { "X-CSRF-Token": document.querySelector("meta[name=csrf-token]")?.content },
      body: new URLSearchParams({ position_seconds: seconds, from_seconds: from }),
      redirect: "manual",
      keepalive: true,
      signal
    })
  }

  async receive(response, seconds) {
    if (response.status === 204) {
      this.known = seconds
      this.signedOutTarget.hidden = true
      this.resumedTarget.hidden = true
    } else if (response.status === 409) {
      this.jumpTo((await response.json()).position_seconds)
    } else if (response.type === "opaqueredirect" || [ 403, 422 ].includes(response.status)) {
      // Foi para a tela de entrar. Também é o caso se outra pessoa entrou neste navegador (403)
      // ou se os cookies foram apagados e o token do formulário não vale mais (422).
      this.signedOutTarget.hidden = false
    }
  }

  // Outro aparelho foi mais longe do que esta página sabia.
  jumpTo(seconds) {
    this.known = seconds
    // Até o salto acontecer, o player ainda responde o tempo antigo, que não pode ser salvo.
    this.jump = { to: seconds, deadline: Date.now() + 5_000 }
    this.player?.seekTo(seconds, true)
    this.resumedTarget.hidden = false
  }
}
