const API_URL = "https://www.youtube.com/iframe_api"

// Quanto esperar pelo player antes de avisar que ele não carregou.
export const LOAD_LIMIT = 10_000 // ms

// O script do YouTube é um só para o app inteiro, e avisa que está pronto por uma função global.
let api

export function loadApi() {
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
