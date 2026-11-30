import { type ClassValue, clsx } from 'clsx'
import { twMerge } from 'tailwind-merge'

/** Combina clases condicionales y resuelve conflictos de Tailwind. */
export function cn(...inputs: ClassValue[]) {
  return twMerge(clsx(inputs))
}

/**
 * Formatea un valor en pesos colombianos como "$410.000": sin espacio, sin decimales y con punto de miles, igual que
 * `format_price` del backend y `formatCOP` de la app. No usa `Intl` (su resultado cambia con el navegador y mete un
 * espacio). Acepta números o los strings que DRF envía para los DecimalField; devuelve `fallback` si no es un número.
 * "COP" va aparte, solo donde haga falta.
 */
export function formatCurrency(
  amount: number | string | null | undefined,
  fallback = '—',
): string {
  if (amount === null || amount === undefined || amount === '') return fallback
  const value = typeof amount === 'number' ? amount : parseFloat(amount)
  if (!Number.isFinite(value)) return fallback
  // La mitad exacta va al par (ROUND_HALF_EVEN), igual que `Decimal` en `format_price` del backend: 2,5 → 2 y 3,5 → 4.
  // Los precios traen a lo sumo 2 decimales y ,50 es exacto en binario, así que la comparación con 0,5 es exacta.
  const abs = Math.abs(value)
  const whole = Math.floor(abs)
  const fraction = abs - whole
  const rounded = fraction > 0.5 || (fraction === 0.5 && whole % 2 === 1) ? whole + 1 : whole
  const digits = String(rounded).replace(/\B(?=(\d{3})+(?!\d))/g, '.')
  return `${value < 0 && rounded > 0 ? '-' : ''}$${digits}`
}

const relativeFormatter = new Intl.RelativeTimeFormat('es-CO', { numeric: 'auto' })
const shortDateFormatter = new Intl.DateTimeFormat('es-CO', { day: 'numeric', month: 'short', year: 'numeric' })

/**
 * Tiempo relativo en español ("hace 5 minutos", "ayer"). Pasada una semana muestra la fecha corta.
 * Devuelve `fallback` si la fecha no es válida.
 */
export function formatRelativeTime(
  value: string | Date | null | undefined,
  now: Date = new Date(),
  fallback = '',
): string {
  if (!value) return fallback
  const date = value instanceof Date ? value : new Date(value)
  if (Number.isNaN(date.getTime())) return fallback

  const seconds = Math.round((date.getTime() - now.getTime()) / 1000)
  const abs = Math.abs(seconds)
  if (abs < 60) return 'hace un momento'
  if (abs < 3600) return relativeFormatter.format(Math.round(seconds / 60), 'minute')
  if (abs < 86400) return relativeFormatter.format(Math.round(seconds / 3600), 'hour')
  if (abs < 7 * 86400) return relativeFormatter.format(Math.round(seconds / 86400), 'day')
  return shortDateFormatter.format(date)
}
