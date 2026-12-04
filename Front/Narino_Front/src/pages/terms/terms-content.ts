import terminos from './terminos.json'

/**
 * Los Términos y condiciones (V-0037, G). El texto está en `terminos.json`: lo muestra esta web y la app lo compara
 * con el suyo en sus pruebas. La versión es TERMS_VERSION del backend, la que se guarda al aceptarlos.
 *
 * `{comision}` se reemplaza por el porcentaje vigente que dice el backend (GET /legal/).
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
  sections: TermsSection[]
}

export const TERMS: TermsDocument = terminos
export const COMISION = '{comision}'
