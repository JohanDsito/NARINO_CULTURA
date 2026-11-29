import axios from 'axios'

/** El mensaje (detail) que el servidor envió en una respuesta de error, o null si no hay uno. */
export function getServerDetail(error: unknown): string | null {
  if (!axios.isAxiosError(error)) return null
  const detail = (error.response?.data as { detail?: unknown } | undefined)?.detail
  return typeof detail === 'string' ? detail : null
}

export function getApiErrorMessage(error: unknown): string {
  if (axios.isAxiosError(error)) {
    const data = error.response?.data as unknown
    if (typeof data === 'string') return data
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

