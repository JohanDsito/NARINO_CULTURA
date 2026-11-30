import { describe, expect, it } from 'vitest'

import type { Auction } from '@/types'
import {
  DURATION_DAYS,
  auctionDuration,
  buildCreatePayload,
  buildUpdatePayload,
  defaultStart,
  durationLabel,
  exactDurationLabel,
  toLocalInput,
} from '@/utils/auctionSchedule'

const HOUR = 3_600_000
const DAY = 24 * HOUR

/** Subasta guardada que empieza a una hora local conocida y dura `ms`. */
function saved(start: string, ms: number, base = '300000'): Auction {
  const startsAt = new Date(start)
  return {
    id: 'a1',
    artwork: 'o1',
    seller: 'u1',
    base_price: base,
    current_price: base,
    highest_bidder: null,
    status: 'PENDIENTE',
    starts_at: startsAt.toISOString(),
    ends_at: new Date(startsAt.getTime() + ms).toISOString(),
    winner: null,
    created_at: '',
    updated_at: '',
  }
}

describe('duraciones', () => {
  it('ofrece las mismas duraciones que la app', () => {
    expect(DURATION_DAYS).toEqual([1, 3, 7, 14, 30])
    expect(durationLabel(1)).toBe('1 día')
    expect(durationLabel(7)).toBe('7 días')
  })

  it('la duración exacta no se redondea: días enteros, horas, horas y minutos, o minutos', () => {
    expect(exactDurationLabel(3 * DAY)).toBe('3 días')
    expect(exactDurationLabel(DAY)).toBe('1 día')
    expect(exactDurationLabel(36 * HOUR)).toBe('36 h')
    expect(exactDurationLabel(12 * HOUR)).toBe('12 h')
    expect(exactDurationLabel(1.5 * HOUR)).toBe('1 h 30 min')
    expect(exactDurationLabel(45 * 60_000)).toBe('45 min')
  })

  it('calcula la duración guardada', () => {
    expect(auctionDuration(saved('2030-03-10T09:00', 36 * HOUR))).toBe(36 * HOUR)
  })
})

describe('fechas del formulario', () => {
  it('toLocalInput da la hora local sin segundos y con ceros', () => {
    expect(toLocalInput(new Date(2030, 0, 5, 7, 3, 59))).toBe('2030-01-05T07:03')
  })

  it('el inicio propuesto es mañana a la hora en punto', () => {
    expect(defaultStart(new Date(2030, 4, 20, 14, 37, 12))).toBe('2030-05-21T14:00')
    expect(defaultStart()).toMatch(/^\d{4}-\d{2}-\d{2}T\d{2}:00$/)
  })
})

describe('buildCreatePayload', () => {
  it('manda el precio como texto y las fechas en UTC (Z), con el fin a los días elegidos', () => {
    const body = buildCreatePayload('o1', { basePrice: 300000, start: '2030-01-01T10:00', days: 3 })
    expect(body.artwork).toBe('o1')
    expect(body.base_price).toBe('300000')
    expect(body.starts_at).toBe(new Date(2030, 0, 1, 10, 0).toISOString())
    expect(body.starts_at.endsWith('Z')).toBe(true)
    expect(body.ends_at.endsWith('Z')).toBe(true)
    expect(new Date(body.ends_at).getTime() - new Date(body.starts_at).getTime()).toBe(3 * DAY)
  })
})

describe('buildUpdatePayload: solo viaja lo que cambió', () => {
  const original = saved('2030-03-10T09:00', 36 * HOUR)
  const sameStart = '2030-03-10T09:00'

  it('sin cambios no manda nada', () => {
    expect(buildUpdatePayload(original, { basePrice: 300000, start: sameStart, days: null })).toEqual({})
  })

  it('solo el precio: manda solo base_price y la subasta de 36 h sigue en 36 h', () => {
    expect(buildUpdatePayload(original, { basePrice: 350000, start: sameStart, days: null })).toEqual({
      base_price: '350000',
    })
  })

  it('solo la duración: manda ends_at contado desde el inicio guardado', () => {
    const body = buildUpdatePayload(original, { basePrice: 300000, start: sameStart, days: 7 })
    expect(Object.keys(body)).toEqual(['ends_at'])
    expect(body.ends_at).toBe(new Date(new Date(original.starts_at).getTime() + 7 * DAY).toISOString())
  })

  it('el inicio: manda las dos fechas y conserva la duración exacta (36 h)', () => {
    const body = buildUpdatePayload(original, { basePrice: 300000, start: '2030-03-12T18:30', days: null })
    expect(body.starts_at).toBe(new Date(2030, 2, 12, 18, 30).toISOString())
    expect(new Date(body.ends_at!).getTime() - new Date(body.starts_at!).getTime()).toBe(36 * HOUR)
    expect(body.base_price).toBeUndefined()
  })

  it('el inicio y la duración: el fin se calcula con la duración nueva', () => {
    const body = buildUpdatePayload(original, { basePrice: 300000, start: '2030-03-12T18:30', days: 1 })
    expect(new Date(body.ends_at!).getTime() - new Date(body.starts_at!).getTime()).toBe(DAY)
  })

  it('un inicio guardado con segundos no cuenta como cambio si el campo muestra el mismo minuto', () => {
    const withSeconds = { ...original, starts_at: new Date(2030, 2, 10, 9, 0, 42).toISOString() }
    expect(buildUpdatePayload(withSeconds, { basePrice: 300000, start: sameStart, days: null })).toEqual({})
  })
})
