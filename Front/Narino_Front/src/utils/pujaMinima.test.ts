import { describe, expect, it } from 'vitest'

import { pujaMinima } from './pujaMinima'

describe('pujaMinima', () => {
  it('sube el porcentaje sobre el precio actual', () => {
    expect(pujaMinima(100000, 5)).toBe(105000)
    expect(pujaMinima(105000, 5)).toBe(110250)
  })

  it('redondea hacia arriba al peso sin arrastrar el ruido de los decimales', () => {
    expect(pujaMinima(100001, 5)).toBe(105002)
    expect(pujaMinima(110250, 5)).toBe(115763)
  })

  it('sin incremento basta con un peso más', () => {
    expect(pujaMinima(200000, 0)).toBe(200001)
    expect(pujaMinima(200000.5, 0)).toBe(200001)
  })
})
