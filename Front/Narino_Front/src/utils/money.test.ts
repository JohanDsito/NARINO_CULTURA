import { describe, expect, it } from 'vitest'

import { formatCurrency } from '@/utils'

describe('formatCurrency', () => {
  it('da "$410.000": sin espacio, sin decimales y con punto de miles', () => {
    expect(formatCurrency(410000)).toBe('$410.000')
    expect(formatCurrency('410000')).toBe('$410.000')
    expect(formatCurrency('410000.00')).toBe('$410.000')
    expect(formatCurrency(1500000)).toBe('$1.500.000')
    expect(formatCurrency(1234567890)).toBe('$1.234.567.890')
  })

  it('valores chicos, cero y redondeo', () => {
    expect(formatCurrency(0)).toBe('$0')
    expect(formatCurrency(999)).toBe('$999')
    expect(formatCurrency(1000)).toBe('$1.000')
    expect(formatCurrency('1000.6')).toBe('$1.001')
  })

  it('un negativo lleva el signo delante; un casi cero no queda como "-$0"', () => {
    expect(formatCurrency(-5000)).toBe('-$5.000')
    expect(formatCurrency(-0.2)).toBe('$0')
  })

  it('usa el valor de reserva si no es un número', () => {
    expect(formatCurrency(null)).toBe('—')
    expect(formatCurrency(undefined)).toBe('—')
    expect(formatCurrency('')).toBe('—')
    expect(formatCurrency('abc', 'Sin precio')).toBe('Sin precio')
    expect(formatCurrency(Number.NaN)).toBe('—')
  })
})
