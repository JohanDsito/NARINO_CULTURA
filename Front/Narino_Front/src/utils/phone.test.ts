import { describe, expect, it } from 'vitest'

import { PHONE_MESSAGE, isValidPhone } from '@/utils/phone'

describe('isValidPhone', () => {
  it('el mensaje es el del contrato', () => {
    expect(PHONE_MESSAGE).toBe('Escribe un teléfono válido (7 a 15 dígitos)')
  })

  it('acepta vacío y teléfonos de 7 a 15 dígitos con espacios, + y -', () => {
    for (const ok of ['', '   ', '1234567', '3001234567', '+57 300-123 4567', ' 3001234567 ', '1'.repeat(15), '+57 300 123 45 67 89 0' /* 22 caracteres con espacios */]) {
      expect(isValidPhone(ok), ok).toBe(true)
    }
  })

  it('rechaza menos de 7 o más de 15 dígitos, más de 25 caracteres, letras, otros símbolos y solo separadores', () => {
    for (const bad of [
      '123456',
      '1'.repeat(16),
      '3 0 0 1 2 3 4 5 6 7 8 9 0 1 2', // 29 caracteres, 15 dígitos: pasa los dígitos pero no el largo
      '1 2 3 4 5 6 7 8 9 0 1 2 3 4 5 6',
      'abc1234567',
      '300\t1234567', // un tabulador no es un espacio
      '300\n1234567',
      '300 1234567', // espacio duro
      '300#1234567',
      '-------',
      '+++ +++ +++',
    ]) {
      expect(isValidPhone(bad), bad).toBe(false)
    }
  })
})
