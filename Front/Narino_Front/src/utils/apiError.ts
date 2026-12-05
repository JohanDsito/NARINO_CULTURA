import axios from 'axios'

import { ACEPTA_PARA_CONTINUAR, CODIGO_POR_ACEPTAR } from '@/components/legal/textos-legales'

/** V-0037 (G): con `legal_pending` la web ya abrió «Actualizamos los términos y la política»; el texto es el propio. */
function porAceptar(data: unknown): boolean {
  return !!data && typeof data === 'object' && (data as { code?: unknown }).code === CODIGO_POR_ACEPTAR
}

/** El mensaje (detail) que el servidor envió en una respuesta de error, o null si no hay uno. */
export function getServerDetail(error: unknown): string | null {
  if (!axios.isAxiosError(error)) return null
  if (porAceptar(error.response?.data)) return ACEPTA_PARA_CONTINUAR
  const detail = (error.response?.data as { detail?: unknown } | undefined)?.detail
  return typeof detail === 'string' ? detail : null
}

/**
 * El inicio de sesión fue rechazado porque el correo aún no está verificado. Primero mira el `code` estable que
 * envía el servidor (`email_not_verified`); el texto ("Debe verificar su email…") queda solo como respaldo.
 */
export function isEmailNotVerifiedError(error: unknown): boolean {
  if (!axios.isAxiosError(error)) return false
  const code = (error.response?.data as { code?: unknown } | undefined)?.code
  return code === 'email_not_verified' || /verificar su (email|correo)/i.test(getApiErrorMessage(error))
}

export function getApiErrorMessage(error: unknown): string {
  if (axios.isAxiosError(error)) {
    const data = error.response?.data as unknown
    if (typeof data === 'string') return data
    if (porAceptar(data)) return ACEPTA_PARA_CONTINUAR
    if (data && typeof data === 'object') {
      const maybeDetail = (data as { detail?: unknown }).detail
      if (typeof maybeDetail === 'string') return maybeDetail
      const firstKey = Object.keys(data as Record<string, unknown>)[0]
      const value = (data as Record<string, unknown>)[firstKey]
      if (typeof value === 'string') return value
      if (Array.isArray(value) && typeof value[0] === 'string') return value[0]
    }
    return 'No fue posible completar la solicitud.'
  }
  if (error instanceof Error) return error.message
  return 'Ocurrió un error inesperado.'
}


/** Errores por campo de una respuesta 400 de DRF (`{"email": ["…"]}`): el primer mensaje de cada campo. */
export function getApiFieldErrors(error: unknown): Record<string, string> {
  if (!axios.isAxiosError(error)) return {}
  const data = error.response?.data as unknown
  if (!data || typeof data !== 'object' || Array.isArray(data)) return {}
  const out: Record<string, string> = {}
  for (const [field, value] of Object.entries(data as Record<string, unknown>)) {
    const message = Array.isArray(value) ? value[0] : value
    if (typeof message === 'string') out[field] = message
  }
  return out
}
