import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"
import { Passing } from "controllers/learning/passing"
import { LOAD_LIMIT, loadApi } from "controllers/learning/youtube"

const SAVE_EVERY = 10_000 // ms

// Com start no último segundo, o player não toca nem avisa que terminou.
const END_MARGIN = 2 // s

// Um salto menor que isto não precisa de caminho de volta.
const NEAR = 30 // s

// Quanto assistir depois de um salto para o fim do vídeo concluir a aula: quem só foi ver um trecho perto
// do fim não a assistiu.
const WATCH_BEFORE_ENDING = 60 // s

const PLAY_LIMIT = 3_000 // ms

// A menos disto do ponto pedido, o salto já aconteceu.
const ARRIVED = 5 // s

// O YouTube não avisa quando o vídeo chega a um segundo: é preciso perguntar.
const WATCH_EVERY = 250 // ms

// Depois de pedir a pausa, o player ainda pode avisar que está tocando. Depois disto, foi a pessoa.
const PAUSE_LIMIT = 1_000 // ms

const TEXT_FIELDS = "textarea, [contenteditable], input:not([type=button], [type=submit], [type=checkbox], [type=radio])"

// Guardado no navegador: quem espia o fim, sai e continua a aula depois também não a assistiu.
const watchedStore = {
  read: key => {
    try { return localStorage.getItem(key) } catch { return null }
  },
  write: (key, seconds) => {
    try {
      seconds < WATCH_BEFORE_ENDING ? localStorage.setItem(key, seconds) : localStorage.removeItem(key)
    } catch {
      // Sem armazenamento, a regra vale só enquanto a página está aberta.
    }
  }
}

// Como no servidor: 12:34, ou 1:02:30 a partir de uma hora.
function clock(seconds) {
  const two = number => String(number).padStart(2, "0")
  const hours = Math.floor(seconds / 3600)
  const minutes = Math.floor(seconds / 60) % 60
  return hours > 0 ? `${hours}:${two(minutes)}:${two(seconds % 60)}` : `${minutes}:${two(seconds % 60)}`
}

// Toca o vídeo a partir do ponto salvo e envia a posição enquanto a pessoa assiste. O que gravar
// é decisão do servidor. Uma falha no envio nunca chega ao player.
export default class extends Controller {
  static targets = [ "frame", "unavailable", "resumed", "return", "origin", "blocked", "blockedAt", "changed",
    "question", "decision", "place", "announcement" ]
  // Sem saveUrl, nada é enviado: quem ensina e não é matriculado só assiste.
  // saved é o ponto salvo. asked, só para quem vem de uma pergunta, é o trecho dela, onde o vídeo abre.
  static values = { videoId: String, saved: Number, asked: Number, saveUrl: String, completeUrl: String }

  async connect() {
    // A última posição que o servidor confirmou.
    this.known = this.savedValue
    // Quanto a pessoa assistiu desde o último salto, talvez em outra visita. Sem salto, não importa.
    this.watched = Number(watchedStore.read(this.watchedKey) ?? Infinity)
    this.loading = setTimeout(() => this.showUnavailable(), LOAD_LIMIT)
    this.passing = new Passing()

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
      playerVars: { playsinline: 1, start: this.hasAskedValue ? this.askedValue : this.savedValue },
      events: {
        onReady: () => this.open(),
        onPlaybackRateChange: () => this.countWatched(this.playingSince !== undefined),
        onStateChange: ({ data }) => this.changeState(data),
        // Removido, privado ou sem incorporação: o YouTube não usa um código confiável para cada
        // caso, então qualquer erro leva ao mesmo aviso.
        onError: () => this.fail()
      }
    })
  }

  open() {
    this.ready = true
    if (this.hasAskedValue) {
      const start = this.reachable(this.askedValue)
      // Com start além do fim, o YouTube recomeçaria do zero.
      if (start !== this.askedValue) this.player.cueVideoById({ videoId: this.videoIdValue, startSeconds: start })
      this.landing = { second: start }
      this.watched = 0
      this.offerReturn(this.savedValue, start)
    }
    this.showAvailable()

    if (this.wanted !== undefined) this.moveTo(this.wanted)
    this.wanted = undefined
  }

  disconnect() {
    this.leave()
    clearTimeout(this.loading)
    clearTimeout(this.playing)
    clearInterval(this.timer)
    clearInterval(this.watching)
    this.player?.destroy()
    this.player = undefined
    this.started = false
    this.ready = false
  }

  // Volta do bfcache com a página inteira como estava, talvez já ultrapassada por outro aparelho.
  restore({ persisted }) {
    if (persisted) window.location.reload()
  }

  // Um envio por vez, da posição ou do fim do vídeo: dois juntos poderiam chegar fora de ordem.
  async save() {
    this.rememberWatched()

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
    } else if (response.status === 404) {
      // A aula foi removida, e a resposta diz isso no lugar do botão.
      this.finished = false
      Turbo.renderStreamMessage(await response.text())
    } else if (this.isSignedOut(response)) {
      // A aula fica por concluir. Ir para a tela de entrar apagaria o que a pessoa está escrevendo na página.
      this.finished = false
      this.dispatch("signed-out")
    }
  }

  // Não dá para esperar a resposta: a página vai embora, e keepalive faz o envio terminar sem ela.
  leave() {
    this.rememberWatched()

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
    this.wanted = undefined
    this.announce()
  }

  showAvailable() {
    clearTimeout(this.loading)
    if (!this.failed) this.unavailableTarget.hidden = true
    this.announce()
  }

  // Para quem usa video:time saber que a resposta pode ter mudado.
  announce() {
    this.dispatch("availability", { prefix: "video", target: document })
  }

  // Responde a video:time na hora, no próprio evento. Sem vídeo, não responde.
  tellTime({ detail }) {
    if (!this.ready || this.failed) return

    detail.videoId = this.videoIdValue
    detail.seconds = this.moment
    detail.label = clock(detail.seconds)
  }

  // Alguém na página pediu um trecho do vídeo. Em uma página antiga, pode ser um trecho do vídeo novo.
  seek({ detail: { seconds, videoId } }) {
    if (videoId !== this.videoIdValue) {
      this.showChanged()
      this.changedTarget.scrollIntoView({ block: "center" })
      return
    }

    if (this.failed || !this.unavailableTarget.hidden) {
      this.unavailableTarget.scrollIntoView({ block: "center" })
      return
    }

    this.playerElement.scrollIntoView({ block: "nearest" })
    if (this.ready) this.moveTo(seconds)
    else this.wanted = seconds
  }

  // O minuto de uma decisão na lista: vai até lá, sem parar nela.
  visit({ params: { second } }) {
    this.seek({ detail: { seconds: second, videoId: this.videoIdValue } })
  }

  // O caminho de volta é para antes do primeiro salto: um segundo salto não o muda.
  moveTo(seconds) {
    const to = this.reachable(seconds)
    this.offerReturn(this.origin ?? (this.ended ? 0 : this.moment), to)
    this.playFrom(to)
  }

  goBack() {
    const { origin } = this
    this.offerReturn()
    this.playFrom(origin)
    this.player.getIframe().focus()
  }

  // Quem estava no começo, ou perto de onde o salto leva, não tem para onde voltar.
  offerReturn(origin = 0, to = 0) {
    this.origin = origin > 0 && Math.abs(origin - to) >= NEAR ? origin : undefined
    this.returnTarget.hidden = this.origin === undefined
    if (this.origin !== undefined) this.originTarget.textContent = clock(this.origin)
  }

  playFrom(seconds) {
    // O trecho de um salto anterior que ainda esperava o toque já não vale.
    this.touchAt = undefined
    this.watched = 0
    if (this.playingSince !== undefined) this.playingSince = Date.now()

    this.jumpTo(seconds)
    this.player.playVideo()
    this.blockedTarget.hidden = true
    clearTimeout(this.playing)
    this.playing = setTimeout(() => this.askForTouch(seconds), PLAY_LIMIT)
  }

  // O navegador pode recusar tocar sem um toque no próprio vídeo.
  askForTouch(seconds) {
    if (this.failed || this.player.getPlayerState() === this.states.PLAYING) return

    this.touchAt = seconds
    this.blockedAtTarget.textContent = clock(seconds)
    this.blockedTarget.hidden = false
  }

  // Tocou. Se foi pelo toque que a página pediu, garante o trecho.
  startPlaying() {
    clearTimeout(this.playing)
    this.blockedTarget.hidden = true

    const seconds = this.touchAt
    this.touchAt = undefined
    if (seconds !== undefined && Math.abs(this.player.getCurrentTime() - seconds) >= ARRIVED) this.jumpTo(seconds)
  }

  // O tempo do vídeo, e não do relógio: quem assiste em dobro vê um minuto em trinta segundos.
  countWatched(playing) {
    if (this.playingSince !== undefined) this.watched += (Date.now() - this.playingSince) / 1000 * this.rate

    this.playingSince = playing ? Date.now() : undefined
    this.rate = this.player.getPlaybackRate()
  }

  // Vai junto com a posição: só depois que o vídeo toca, um salto muda o ponto salvo.
  rememberWatched() {
    if (!this.started) return

    this.countWatched(this.playingSince !== undefined)
    watchedStore.write(this.watchedKey, this.watched)
  }

  get watchedKey() {
    return `watched:${this.saveUrlValue}`
  }

  // No último segundo e além dele, o player não toca ou recomeça do zero.
  reachable(seconds) {
    const duration = this.player.getDuration()
    return Math.max(0, Math.floor(duration > 0 ? Math.min(seconds, duration - END_MARGIN) : seconds))
  }

  // Onde o vídeo está, onde abriria ou, durante um salto, aonde ele vai.
  get moment() {
    if (this.touchAt !== undefined) return this.touchAt
    if (this.jump && !this.hasArrived()) return this.jump.to

    return this.reachable(this.player.getCurrentTime())
  }

  changeState(state) {
    if (state === this.states.PLAYING) {
      this.failed = false
      this.showAvailable()
      this.startPlaying()
    }
    if (this.failed) return

    this.countWatched(state === this.states.PLAYING)
    if (state === this.states.PAUSED && this.stopped) this.stopped.paused = true

    // Antes de tocar, o player passa pelo tempo 0. Salvar ali apagaria o ponto onde a pessoa parou.
    if (state === this.states.PLAYING && !this.started) {
      this.started = true
      this.timer = setInterval(() => this.save(), SAVE_EVERY)
      this.stopWhereItWasLeft()
    }
    if (!this.started) return

    this.follow(state === this.states.PLAYING)

    if (state === this.states.PLAYING) this.ended = false
    if (state === this.states.PAUSED) this.save()
    if (state === this.states.ENDED) {
      // Pouco depois de um salto, chegar ao fim não é ter assistido: a posição para antes dele.
      this.ended = this.watched >= WATCH_BEFORE_ENDING
      this.finished = this.ended && this.hasCompleteUrlValue
      this.save()
    }
  }

  // Em que segundo a pessoa está, ou undefined quando ainda não dá para saber.
  get position() {
    if (!this.started || this.failed) return
    // Quem terminou recomeça do início.
    if (this.ended) return 0
    // Quem sai com a pergunta aberta volta a ela.
    if (this.stopped) return this.reachable(this.stopped.second)

    if (this.jump) {
      if (!this.hasArrived()) return
      this.jump = undefined
    }

    // Quem já passou da pergunta, sem responder, não volta a ela: abre logo depois.
    const seconds = this.reachable(this.player.getCurrentTime())
    return this.pendingDecisions.some(({ second }) => second === seconds) ? this.reachable(seconds + 1) : seconds
  }

  hasArrived() {
    return Math.abs(this.player.getCurrentTime() - this.jump.to) < ARRIVED || Date.now() > this.jump.deadline
  }

  canSave(seconds) {
    return this.hasSaveUrlValue && !this.outdated && seconds !== undefined && seconds !== this.known
  }

  sendPosition(seconds, from, signal) {
    return this.request("PATCH", this.saveUrlValue, { position_seconds: seconds, from_seconds: from, video_id: this.videoIdValue }, signal)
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
      this.catchUp((await response.json()).position_seconds)
    } else if (response.status === 412) {
      this.outdated = true
      this.showChanged()
    } else if (this.isSignedOut(response)) {
      this.dispatch("signed-out")
    }
  }

  // Quem ensina trocou o vídeo com a página aberta. O antigo continua tocando aqui, e chegar ao fim dele conclui
  // a aula, mas a posição não serve mais.
  showChanged() {
    this.hideMessages()
    this.changedTarget.hidden = false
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
  catchUp(seconds) {
    this.known = seconds
    this.jumpTo(seconds)
    this.resumedTarget.hidden = false
  }

  jumpTo(seconds) {
    if (this.stopped) this.putBack()
    this.passing.forget()
    this.landing = { second: seconds }
    // Até o salto acontecer, o player ainda responde o tempo antigo, que não pode ser salvo.
    this.jump = { to: seconds, deadline: Date.now() + 5_000 }
    this.player?.seekTo(seconds, true)
  }

  // As decisões: o vídeo para nas pendentes, e a pergunta abre logo abaixo dele. Tocar pelo próprio player
  // sempre segue o vídeo.

  // Na ordem do vídeo. O servidor tira a marca de pendente ao trocar o bloco de uma que foi respondida.
  get pendingDecisions() {
    return this.decisionTargets
      .filter(({ dataset }) => dataset.pending === "true")
      .map(element => ({ element, second: Number(element.dataset.second) }))
      .sort((a, b) => a.second - b.second)
  }

  // O vídeo começou ou deixou de tocar.
  follow(playing) {
    clearInterval(this.watching)
    if (!playing) return

    if (this.stopped && !this.stopped.paused && Date.now() - this.stopped.at < PAUSE_LIMIT) {
      this.player.pauseVideo()
      return
    }

    this.passing.resume()
    this.watching = setInterval(() => this.watch(), WATCH_EVERY)
    // A pessoa tocou o vídeo pelo player, com a pergunta aberta.
    if (this.stopped) this.stopAtNext(this.putBack())
  }

  watch() {
    const time = this.player.getCurrentTime()
    const passed = this.passing.advance(time, this.player.getPlaybackRate())
    if (passed) this.stopAt(this.pendingDecisions.find(({ second }) => second > passed.from && second <= passed.to && second !== this.landing?.second))
    this.land(time)
  }

  // Quem foi levado pela página até o segundo de uma decisão quer ver o trecho, e não parar nele. Quem segue o vídeo
  // também não para de novo na mesma: ao pausar, o player recua um pouco. Vale até o vídeo passar dali.
  land(time) {
    if (!this.landing) return

    const near = Math.abs(time - this.landing.second) < 1
    if (near) this.landing.reached = true
    else if (this.landing.reached) this.landing = undefined
  }

  // Saiu da página com a pergunta aberta: o vídeo abre no segundo dela, e ela volta assim que ele toca.
  stopWhereItWasLeft() {
    const time = this.player.getCurrentTime()
    const isThere = time === 0 || Math.abs(time - this.savedValue) < 2
    if (this.landing || !isThere) return

    this.stopAt(this.pendingDecisions.find(({ second }) => second === this.savedValue))
  }

  // A velocidade pode passar por duas decisões seguidas antes da pausa.
  stopAtNext(second) {
    const { time } = this.passing
    if (Math.abs(this.player.getCurrentTime() - time) >= 1) return

    const next = this.pendingDecisions.find(each => each.second > second && each.second <= time)
    this.stopAt(next)
    return next
  }

  async stopAt(decision) {
    if (!decision) return

    const stopped = this.stopped = {
      second: decision.second, at: Date.now(), paused: this.player.getPlayerState() === this.states.PAUSED
    }
    this.player.pauseVideo()

    const field = document.activeElement
    if (field?.matches(TEXT_FIELDS)) {
      this.keepInPlace(field, () => this.showQuestion(decision.element))
      this.announcementTarget.textContent = `O vídeo parou em uma decisão. ${this.headingOf(decision.element).textContent}`
      return
    }

    this.showQuestion(decision.element)
    // No iPhone, a página não consegue. A pergunta espera a pessoa sair, e tocar segue o vídeo.
    if (document.fullscreenElement) await document.exitFullscreen().catch(() => {})
    if (this.stopped === stopped) this.reveal(decision.element)
  }

  showQuestion(element) {
    this.questionTarget.replaceChildren(element)
    this.questionTarget.hidden = false
  }

  // Com parte da pergunta fora da tela, a página mostra o vídeo no topo e ela logo abaixo, e só passa do vídeo se
  // nem a primeira opção couber.
  reveal(element) {
    const heading = this.headingOf(element)
    const option = element.querySelector("button")
    if (!this.isInView(this.questionTarget)) this.playerElement.scrollIntoView({ block: "start" })
    if (!this.isInView(option)) option.scrollIntoView({ block: "nearest" })
    heading.focus({ preventScroll: true })
  }

  // "Pular" e "Continuar". Nenhum fala com o servidor.
  resume() {
    if (!this.stopped || this.stopAtNext(this.putBack())) return

    this.playerElement.scrollIntoView({ block: "nearest" })
    this.player.playVideo()
    clearTimeout(this.playing)
    this.playing = setTimeout(() => this.askForTouch(this.moment), PLAY_LIMIT)
  }

  // A pergunta, ou a divisão que entrou no lugar dela, volta para a lista. Devolve o segundo dela.
  putBack() {
    const { second } = this.stopped
    const element = this.questionTarget.firstElementChild
    const hadFocus = element.contains(document.activeElement)

    this.stopped = undefined
    this.landing = { second, reached: true }
    this.placeTargets.find(({ dataset }) => dataset.decision === element.id).append(element)
    this.questionTarget.hidden = true
    this.announcementTarget.textContent = ""
    if (hadFocus) this.player.getIframe().focus({ preventScroll: true })
    return second
  }

  // A pergunta entra acima de onde a pessoa escreve. Nem todo navegador segura a página sozinho.
  keepInPlace(field, change) {
    const top = field.getBoundingClientRect().top
    change()
    requestAnimationFrame(() => requestAnimationFrame(() => {
      const moved = field.getBoundingClientRect().top - top
      if (Math.abs(moved) > 1) window.scrollBy(0, moved)
    }))
  }

  headingOf(element) {
    return element.querySelector("[tabindex='-1']")
  }

  isInView(element) {
    const { top, bottom } = element.getBoundingClientRect()
    return top >= 0 && bottom <= window.innerHeight
  }

  get playerElement() {
    return this.element.querySelector(".player")
  }
}
