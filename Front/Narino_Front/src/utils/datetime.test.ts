import { describe, expect, it } from 'vitest'

import { localInputToIso, toLocalInput } from '@/utils/datetime'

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
})
