// Regla de teléfono (contrato común web, app y backend): opcional; si viene, de 7 a 25 caracteres, solo dígitos,
// espacios, "+" y "-", y entre 7 y 15 dígitos.
export const PHONE_MESSAGE = 'Escribe un teléfono válido (7 a 15 dígitos)'

// Solo el espacio común (no \s: aceptaría tabuladores, saltos de línea y el espacio duro), igual que el backend
const PHONE_CHARS = /^[0-9 +-]{7,25}$/

/** Un teléfono vacío es válido (el campo es opcional). */
export function isValidPhone(value: string): boolean {
  const phone = value.trim()
  if (phone === '') return true
  const digits = phone.replace(/\D/g, '').length
  return PHONE_CHARS.test(phone) && digits >= 7 && digits <= 15
}
