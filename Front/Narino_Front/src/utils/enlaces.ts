import { isHttpUrl } from '@/utils/safeUrl'

/** Redes en las que `@usuario` se convierte en el enlace del perfil (#512). La misma regla de la app (`enlaces.dart`). */
const PERFIL_DE_USUARIO: Record<string, (usuario: string) => string> = {
  instagram: (u) => `https://instagram.com/${u}`,
  tiktok: (u) => `https://www.tiktok.com/@${u}`,
  facebook: (u) => `https://facebook.com/${u}`,
  youtube: (u) => `https://www.youtube.com/@${u}`,
}

/**
 * Convierte lo que escribe la persona en un enlace que acepte el backend (`URLField`): agrega `https://` y entiende
 * `@usuario` en Instagram, Facebook, TikTok y YouTube. Vacío sigue vacío (se puede quitar la red).
 */
export function normalizarEnlace(red: string, texto: string): string {
  const valor = texto.trim()
  if (!valor) return ''
  const perfil = PERFIL_DE_USUARIO[red]
  if (valor.startsWith('@') && perfil) return perfil(valor.slice(1))
  return /^https?:\/\//i.test(valor) ? valor : `https://${valor}`
}

/** `true` si el enlace está vacío o es http(s) con dominio. */
export function enlaceValido(enlace: string): boolean {
  return enlace === '' || (isHttpUrl(enlace) && !enlace.includes(' '))
}
