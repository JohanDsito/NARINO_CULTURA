import { describe, expect, it } from 'vitest'

import { enumerarEnEspanol } from '@/utils/enumerar'

describe('enumerarEnEspanol', () => {
  it('une con comas y una "y" antes del último', () => {
    expect(enumerarEnEspanol([])).toBe('')
    expect(enumerarEnEspanol(['el nombre'])).toBe('el nombre')
    expect(enumerarEnEspanol(['el nombre', 'el lugar'])).toBe('el nombre y el lugar')
    expect(enumerarEnEspanol(['el nombre', 'el lugar', 'la fecha'])).toBe('el nombre, el lugar y la fecha')
  })
})
