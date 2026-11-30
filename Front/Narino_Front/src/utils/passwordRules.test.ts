import { describe, it, expect } from 'vitest'

import { PASSWORD_LENGTH_MESSAGE, passwordField } from '@/utils/passwordRules'

describe('passwordField', () => {
  it('acepta entre 8 y 128 caracteres, sin reglas de composición (NIST SP 800-63B)', () => {
    expect(passwordField.safeParse('12345678').success).toBe(true)
    expect(passwordField.safeParse('solo minusculas y espacios').success).toBe(true)
    expect(passwordField.safeParse('a'.repeat(128)).success).toBe(true)
  })

  it('rechaza menos de 8 y más de 128 con el mensaje del servidor', () => {
    expect(PASSWORD_LENGTH_MESSAGE).toBe('La contraseña debe tener entre 8 y 128 caracteres.')
    for (const value of ['1234567', 'a'.repeat(129)]) {
      const result = passwordField.safeParse(value)
      expect(result.success).toBe(false)
      expect(result.error?.issues[0].message).toBe(PASSWORD_LENGTH_MESSAGE)
    }
  })
})
