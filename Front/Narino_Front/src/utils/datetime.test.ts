import { describe, expect, it } from 'vitest'

import { hoyEnColombia, localInputToIso, toLocalInput } from '@/utils/datetime'

describe('datetime', () => {
  it('toLocalInput da la hora local sin segundos y con ceros', () => {
    expect(toLocalInput(new Date(2030, 0, 5, 7, 3, 59))).toBe('2030-01-05T07:03')
  })

  it('localInputToIso convierte la hora local a UTC con Z, y vuelve al mismo valor', () => {
    const iso = localInputToIso('2030-05-10T18:30')
    expect(iso).toBe(new Date(2030, 4, 10, 18, 30).toISOString())
    expect(iso.endsWith('Z')).toBe(true)
    expect(toLocalInput(new Date(iso))).toBe('2030-05-10T18:30')
  })

  it('hoyEnColombia da la fecha de Colombia, aunque en UTC ya sea el día siguiente', () => {
    // 03:36 UTC del 3 de diciembre son las 10:36 p. m. del 2 en Colombia (así falló el e2e en GitHub)
    expect(hoyEnColombia(new Date('2026-12-03T03:36:00Z'))).toBe('2026-12-02')
    expect(hoyEnColombia(new Date('2026-12-03T05:00:00Z'))).toBe('2026-12-03')
    expect(hoyEnColombia(new Date('2027-01-01T04:59:59Z'))).toBe('2026-12-31')
    expect(hoyEnColombia()).toMatch(/^\d{4}-\d{2}-\d{2}$/)
  })
})
