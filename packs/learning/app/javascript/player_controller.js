import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

const API_URL = "https://www.youtube.com/iframe_api"

const SAVE_EVERY = 10_000 // ms
const LOAD_LIMIT = 10_000 // ms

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
  static targets = [ "frame", "unavailable", "resumed" ]
  // Sem saveUrl, nada é enviado: quem ensina e não é matriculado só assiste.
  static values = { videoId: String, start: Number, saveUrl: String, completeUrl: String }

  async connect() {
    // A última posição que o servidor confirmou.
    this.known = this.startValue
    this.loading = setTimeout(() => this.showUnavailable(), LOAD_LIMIT)

    try {
      this.createPlayer(await loadApi())
    } catch {
      this.showUnavailable()
    }
  }

  createPlayer(YT) {
    // A pessoa pode ter saído enquanto o script carregava.
    if (!this.element.isConnected) return

    this.states = YT.PlayerState
    this.player = new YT.Player(this.frameTarget, {
      videoId: this.videoIdValue,
      width: "100%",
      height: "100%",
      playerVars: { playsinline: 1, start: this.startValue },
      events: {
        onReady: () => this.showAvailable(),
        onStateChange: ({ data }) => this.changeState(data),
        // Removido, privado ou sem incorporação: o YouTube não usa um código confiável para cada
        // caso, então qualquer erro leva ao mesmo aviso.
        onError: () => this.fail()
      }
    })
  }

  disconnect() {
    this.leave()
    clearTimeout(this.loading)
    clearInterval(this.timer)
    this.player?.destroy()
    this.player = undefined
    this.started = false
  }

  // Volta do bfcache com a página inteira como estava, talvez já ultrapassada por outro aparelho.
  restore({ persisted }) {
    if (persisted) window.location.reload()
  }

  // Um envio por vez, da posição ou do fim do vídeo: dois juntos poderiam chegar fora de ordem.
  async save() {
    if (this.saving) {
      this.saveAgain = true
      return
    }

    this.saving = true
    try {
      await (this.finished ? this.complete() : this.savePosition())
    } catch {
      // Sem resposta do servidor. O próximo ciclo tenta de novo, com a posição daquele momento.
    }
    this.saving = false

    if (this.saveAgain) {
      this.saveAgain = false
      this.save()
    }
  }

  async savePosition() {
    const seconds = this.position
    if (!this.canSave(seconds)) return

    this.sending = seconds
    await this.receive(await this.sendPosition(seconds, this.known, AbortSignal.timeout(SAVE_EVERY)), seconds)
  }

  // O vídeo chegou ao fim: conclui a aula, e o servidor volta a posição para o início.
  async complete() {
    const response = await this.sendEnd(AbortSignal.timeout(SAVE_EVERY))
    if (!this.element.isConnected) return

    if (response.ok) {
      this.finished = false
      this.known = 0
      Turbo.renderStreamMessage(await response.text())
      this.hideMessages()
    } else if (this.isSignedOut(response)) {
      // A aula fica por concluir. Ir para a tela de entrar apagaria o que a pessoa está escrevendo na página.
      this.finished = false
      this.dispatch("signed-out")
    }
  }

  // Não dá para esperar a resposta: a página vai embora, e keepalive faz o envio terminar sem ela.
  leave() {
    if (this.finished) {
      this.finished = false
      this.sendEnd().catch(() => {})
      return
    }

    const seconds = this.position
    if (!this.canSave(seconds)) return

    this.sendPosition(seconds, this.saving ? this.sending : this.known).catch(() => {})
    this.known = seconds
  }

  // Com erro, o tempo que o player informa não vale: nada é salvo nem concluído sozinho.
  fail() {
    this.failed = true
    this.showUnavailable()
  }

  showUnavailable() {
    clearTimeout(this.loading)
    this.unavailableTarget.hidden = false
  }

  showAvailable() {
    clearTimeout(this.loading)
    if (!this.failed) this.unavailableTarget.hidden = true
  }

  changeState(state) {
    if (state === this.states.PLAYING) {
      this.failed = false
      this.showAvailable()
    }
    if (this.failed) return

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
      this.finished = this.hasCompleteUrlValue
      this.save()
    }
  }

  // Em que segundo a pessoa está, ou undefined quando ainda não dá para saber.
  get position() {
    if (!this.started || this.failed) return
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

  sendPosition(seconds, from, signal) {
    return this.request("PATCH", this.saveUrlValue, { position_seconds: seconds, from_seconds: from }, signal)
  }

  sendEnd(signal) {
    return this.request("POST", this.completeUrlValue, { ended: 1 }, signal)
  }

  async request(method, url, params, signal) {
    const response = await fetch(url, {
      method,
      headers: {
        "Accept": "text/vnd.turbo-stream.html",
        "X-CSRF-Token": document.querySelector("meta[name=csrf-token]")?.content
      },
      body: new URLSearchParams(params),
      redirect: "manual",
      keepalive: true,
      signal
    })

    // Os cookies mudaram com a página aberta, e a sessão vale: o próximo envio vai com o código novo.
    const newToken = response.headers.get("X-CSRF-Token")
    if (newToken) document.querySelector("meta[name=csrf-token]").content = newToken

    return response
  }

  async receive(response, seconds) {
    if (response.status === 204) {
      this.known = seconds
      this.hideMessages()
    } else if (response.status === 409) {
      this.jumpTo((await response.json()).position_seconds)
    } else if (this.isSignedOut(response)) {
      this.dispatch("signed-out")
    }
  }

  // Foi para a tela de entrar. Também é o caso se outra pessoa entrou neste navegador (403).
  isSignedOut(response) {
    return response.type === "opaqueredirect" || response.status === 403
  }

  hideMessages() {
    this.dispatch("signed-in")
    this.resumedTarget.hidden = true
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
