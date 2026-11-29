import { describe, it, expect } from 'vitest'

import { PASSWORD_LENGTH_MESSAGE, passwordField } from '@/utils/passwordRules'

describe('passwordField', () => {
  it('acepta entre 8 y 14 caracteres', () => {
    expect(passwordField.safeParse('12345678').success).toBe(true)
    expect(passwordField.safeParse('12345678901234').success).toBe(true)
  })

  it('rechaza menos de 8 y más de 14 con el mensaje de longitud', () => {
    for (const value of ['1234567', '123456789012345']) {
      const result = passwordField.safeParse(value)
      expect(result.success).toBe(false)
      expect(result.error?.issues[0].message).toBe(PASSWORD_LENGTH_MESSAGE)
    }
  })
})
