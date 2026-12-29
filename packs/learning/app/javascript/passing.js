// O player e o navegador atrasam as respostas. Até isto a mais que o esperado, o vídeo só andou.
const SLACK = 1 // s

// Por onde o vídeo passou tocando. Um avanço maior do que o tempo no relógio permite é um salto, e não conta.
export class Passing {
  // O vídeo voltou a tocar: o tempo parado não conta como tempo para avançar.
  resume() {
    this.at = Date.now()
  }

  // O vídeo vai para outro lugar, e o que está entre os dois não foi assistido.
  forget() {
    this.time = undefined
  }

  // O trecho desde a última vez, ou nada se o vídeo não andou, voltou ou saltou.
  advance(time, rate) {
    // O player repete o último tempo até receber outro: o relógio só recomeça quando ele muda.
    if (time === this.time) return

    const from = this.time
    const limit = (Date.now() - this.at) / 1000 * rate + SLACK
    this.time = time
    this.at = Date.now()
    if (time > from && time - from <= limit) return { from, to: time }
  }
}
