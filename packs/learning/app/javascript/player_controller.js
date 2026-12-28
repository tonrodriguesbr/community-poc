import { Controller } from "@hotwired/stimulus"

const API_URL = "https://www.youtube.com/iframe_api"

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

export default class extends Controller {
  static targets = [ "frame" ]
  static values = { videoId: String }

  async connect() {
    const YT = await loadApi()
    // A pessoa pode ter saído enquanto o script carregava.
    if (!this.element.isConnected) return

    this.player = new YT.Player(this.frameTarget, {
      videoId: this.videoIdValue,
      width: "100%",
      height: "100%",
      playerVars: { playsinline: 1 }
    })
  }

  disconnect() {
    this.player?.destroy()
    this.player = undefined
  }
}
