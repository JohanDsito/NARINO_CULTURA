import type { Auction, AuctionCreatePayload, AuctionUpdatePayload } from '@/types'

/** Duraciones que se ofrecen al abrir una subasta, en días (las mismas de la app). */
export const DURATION_DAYS = [1, 3, 7, 14, 30] as const

/** Precio máximo que admite el backend (DecimalField de 12 dígitos con 2 decimales). */
export const MAX_BASE_PRICE = 9_999_999_999

const MINUTE = 60_000
const HOUR = 60 * MINUTE
const DAY = 24 * HOUR

/** "1 día" o "N días". */
export function durationLabel(days: number): string {
  return days === 1 ? '1 día' : `${days} días`
}

/**
 * Duración exacta de una subasta guardada, sin redondear: "3 días", "36 h", "1 h 30 min" o "45 min".
 * Al editar se muestra así para que la persona vea lo que hay y no se cambie sin que lo pida.
 */
export function exactDurationLabel(ms: number): string {
  if (ms > 0 && ms % DAY === 0) return durationLabel(ms / DAY)
  const hours = Math.floor(ms / HOUR)
  const minutes = Math.round((ms % HOUR) / MINUTE)
  if (hours === 0) return `${minutes} min`
  return minutes === 0 ? `${hours} h` : `${hours} h ${minutes} min`
}

/** Fecha en el formato del campo `datetime-local` (hora local, sin segundos). */
export function toLocalInput(date: Date): string {
  const pad = (n: number) => String(n).padStart(2, '0')
  return (
    `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}` +
    `T${pad(date.getHours())}:${pad(date.getMinutes())}`
  )
}

/** Inicio propuesto al abrir una subasta: mañana a esta misma hora, en punto. */
export function defaultStart(now: Date = new Date()): string {
  const start = new Date(now.getTime() + DAY)
  start.setMinutes(0, 0, 0)
  return toLocalInput(start)
}

export interface AuctionFormValues {
  /** Precio base en pesos, sin decimales. */
  basePrice: number
  /** Inicio en el formato del campo `datetime-local` (hora local). */
  start: string
  /** Duración elegida en días; `null` al editar si la persona no la cambió. */
  days: number | null
}

/** Cuerpo para abrir una subasta: las fechas se envían en UTC (ISO con Z). */
export function buildCreatePayload(
  artwork: string,
  { basePrice, start, days }: AuctionFormValues & { days: number },
): AuctionCreatePayload {
  const startsAt = new Date(start)
  return {
    artwork,
    base_price: String(basePrice),
    starts_at: startsAt.toISOString(),
    ends_at: new Date(startsAt.getTime() + days * DAY).toISOString(),
  }
}

/**
 * Cuerpo para editar una subasta PENDIENTE: solo lo que cambió.
 * - Precio distinto: `base_price`.
 * - Inicio distinto: `starts_at` y `ends_at` (el fin se mueve con la duración elegida o la que ya tenía).
 * - Solo la duración: `ends_at`, contado desde el inicio guardado.
 * Editar solo el precio no toca las fechas (no se redondea una subasta de 36 h a días).
 */
export function buildUpdatePayload(original: Auction, { basePrice, start, days }: AuctionFormValues): AuctionUpdatePayload {
  const payload: AuctionUpdatePayload = {}
  if (basePrice !== parseFloat(original.base_price)) payload.base_price = String(basePrice)

  const originalStart = new Date(original.starts_at)
  const originalDuration = new Date(original.ends_at).getTime() - originalStart.getTime()
  const duration = days === null ? originalDuration : days * DAY

  if (start !== toLocalInput(originalStart)) {
    const startsAt = new Date(start)
    payload.starts_at = startsAt.toISOString()
    payload.ends_at = new Date(startsAt.getTime() + duration).toISOString()
  } else if (days !== null) {
    payload.ends_at = new Date(originalStart.getTime() + duration).toISOString()
  }
  return payload
}

/** Duración guardada de una subasta, en milisegundos. */
export function auctionDuration(auction: Pick<Auction, 'starts_at' | 'ends_at'>): number {
  return new Date(auction.ends_at).getTime() - new Date(auction.starts_at).getTime()
}
