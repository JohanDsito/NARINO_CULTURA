import { describe, expect, it } from 'vitest'

import { listFrom, toPaginated } from '@/api/paginated'

describe('respuestas paginadas', () => {
  it('listFrom acepta la lista sola, la respuesta paginada o nada', () => {
    expect(listFrom([1, 2])).toEqual([1, 2])
    expect(listFrom({ count: 1, next: null, previous: null, results: [3] })).toEqual([3])
    expect(listFrom({})).toEqual([])
    expect(listFrom(null)).toEqual([])
    expect(listFrom(undefined)).toEqual([])
  })

  it('toPaginated envuelve una lista como página única y deja igual una respuesta paginada', () => {
    expect(toPaginated(['a'])).toEqual({ count: 1, next: null, previous: null, results: ['a'] })
    const page = { count: 30, next: 'n', previous: null, results: ['b'] }
    expect(toPaginated(page)).toBe(page)
  })
})
