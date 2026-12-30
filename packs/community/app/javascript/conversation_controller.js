import { Controller } from "@hotwired/stimulus"
import { cable } from "@hotwired/turbo-rails"

// Atualiza a conversa aberta, ou a lista de perguntas da aula, quando algo muda nela. O canal só avisa: quem
// traz o conteúdo é um pedido comum, com a sessão deste navegador. Só os blocos dele são trocados, e o
// formulário fica fora.
export default class extends Controller {
  static targets = [ "frame", "form" ]
  static values = { stream: String, url: String, focus: String }

  async connect() {
    this.focusOnLoad()

    const refresh = () => this.refresh()
    const subscription = await cable.subscribeTo(
      { channel: "Turbo::StreamsChannel", signed_stream_name: this.streamValue },
      // Também ao conectar e ao cair: o canal não guarda o que saiu enquanto estava fora. Uma conexão
      // recusada, por falta de sessão, chega como queda.
      { received: refresh, connected: refresh, disconnected: refresh }
    )

    // A pessoa pode ter saído enquanto a assinatura era criada.
    if (this.element.isConnected) this.subscription = subscription
    else this.leave(subscription)
  }

  disconnect() {
    if (this.subscription) this.leave(this.subscription)
    this.subscription = undefined
  }

  refresh() {
    if (!this.element.isConnected) return

    // Só o reload mantém o que não mudou: definir o endereço, sozinho, trocaria o bloco inteiro.
    this.frameTargets.forEach((frame) => {
      frame.src ??= this.urlValue
      frame.reload()
    })
  }

  // O servidor respondeu com um erro. Sem isto, o Turbo trocaria o que está à vista por "Content missing".
  keep(event) {
    event.preventDefault()
  }

  // Na aula, as respostas ficam acima do campo: uma que chega o empurraria enquanto a pessoa escreve.
  hold({ detail }) {
    const field = this.hasFormTarget && this.formTarget.elements.body
    if (!field || document.activeElement !== field) return

    const { render } = detail
    detail.render = (...elements) => {
      const page = document.documentElement
      const { top } = field.getBoundingClientRect()
      // Alguns navegadores também corrigem a rolagem, e a página andaria duas vezes.
      page.style.overflowAnchor = "none"
      render(...elements)
      window.scrollBy(0, field.getBoundingClientRect().top - top)
      requestAnimationFrame(() => requestAnimationFrame(() => page.style.removeProperty("overflow-anchor")))
    }
  }

  // Depois de editar uma resposta, mostra onde ela está. O Turbo sobe a página ao abrir, e o foco vem depois.
  focusOnLoad() {
    if (!this.hasFocusValue) return

    const focus = () => document.getElementById(this.focusValue)?.focus()
    // Na aula, a conversa abre dentro de um bloco, e a página não carrega de novo.
    if (this.element.closest("turbo-frame")) focus()
    else document.addEventListener("turbo:load", focus, { once: true })
  }

  // A aba voltou a ficar à vista.
  wake() {
    if (document.visibilityState !== "visible") return

    this.reconnect()
    this.refresh()
  }

  // Uma conexão recusada não tenta de novo sozinha. Com ela aberta, isto não faz nada.
  reconnect() {
    this.subscription?.consumer.connect()
  }

  // O que fosse digitado entre o envio e a resposta sumiria quando o campo fosse esvaziado.
  lock({ target }) {
    if (target === this.formTarget) this.setReadOnly(true)
  }

  unlock({ target }) {
    if (target === this.formTarget) this.setReadOnly(false)
  }

  setReadOnly(readOnly) {
    this.formTarget.elements.body.readOnly = readOnly
  }

  // As outras páginas do app não usam a conexão.
  leave(subscription) {
    const { consumer } = subscription
    subscription.unsubscribe()
    if (consumer.subscriptions.subscriptions.length === 0) consumer.disconnect()
  }
}
