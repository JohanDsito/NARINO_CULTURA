/**
 * `true` si el texto es un enlace http(s) con dominio, la misma regla del backend para `ticket_url`.
 * Así un enlace `javascript:` o `data:` nunca llega a un `href` ni al servidor.
 */
export function isHttpUrl(value: string): boolean {
  try {
    const url = new URL(value)
    return (url.protocol === 'http:' || url.protocol === 'https:') && url.hostname.includes('.')
  } catch {
    return false
  }
}
