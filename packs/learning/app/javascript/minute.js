// Um minuto do vídeo como a pessoa o lê e escreve. As regras são as mesmas do servidor, que é quem decide.

// 12:34, ou 1:02:30 a partir de uma hora.
export function clock(seconds) {
  const two = number => String(number).padStart(2, "0")
  const hours = Math.floor(seconds / 3600)
  const minutes = Math.floor(seconds / 60) % 60
  return hours > 0 ? `${hours}:${two(minutes)}:${two(seconds % 60)}` : `${minutes}:${two(seconds % 60)}`
}

// O segundo de um minuto digitado, ou undefined se não é um.
export function parseMinute(text) {
  if (!/^(\d{1,2}:[0-5]\d|\d{1,3}):[0-5]\d$/.test(text)) return

  return text.split(":").reduce((total, part) => total * 60 + Number(part), 0)
}
