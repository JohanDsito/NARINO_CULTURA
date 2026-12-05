import axios from 'axios'

/**
 * Lo que falta cerrar para eliminar la cuenta (V-0037): el 409 del backend con `code: pending_items` trae la lista en
 * frases para la persona (ventas o compras sin entregar, reclamos, subastas en curso). Otro error: `null`.
 */
export function pendientesDeLaCuenta(error: unknown): string[] | null {
  if (!axios.isAxiosError(error)) return null
  const data = error.response?.data as { code?: unknown; pending?: unknown } | undefined
  if (data?.code !== 'pending_items') return null
  return Array.isArray(data.pending) ? data.pending.map(String) : []
}
