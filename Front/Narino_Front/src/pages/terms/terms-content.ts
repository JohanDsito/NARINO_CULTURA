import terminos from './terminos.json'

/**
 * Los Términos y condiciones (V-0037, G). El texto está en `terminos.json`: lo muestra esta web y la app lo compara
 * con el suyo en sus pruebas. La versión es TERMS_VERSION del backend, la que se guarda al aceptarlos.
 *
 * `{comision}` se reemplaza por el porcentaje vigente que dice el backend (GET /legal/). Con una comisión de 0, el texto
 * que la nombra se cambia entero por `commission_zero`: descontar un 0 % no se entiende.
 */
export interface TermsBlock {
  subtitle?: string
  paragraph?: string
  bullets?: string[]
}

export interface TermsSection {
  id: string
  title: string
  blocks: TermsBlock[]
}

export interface TermsDocument {
  version: string
  date: string
  intro: string
  commission_zero: string
  sections: TermsSection[]
}

export const TERMS: TermsDocument = terminos
export const COMISION = '{comision}'

/** "2.5" → "2,5": el porcentaje como se escribe en español. */
function porcentaje(valor: string) {
  return valor.replace('.', ',')
}

/**
 * El texto con la comisión de hoy: con 0, el de `commission_zero`; sin la comisión todavía (`null`), «…», sin
 * inventar una cifra.
 */
export function conComision(texto: string, comision: string | null): string {
  if (!texto.includes(COMISION)) return texto
  if (comision !== null && Number(comision) === 0) return TERMS.commission_zero
  return texto.replaceAll(COMISION, comision === null ? '…' : porcentaje(comision))
}
