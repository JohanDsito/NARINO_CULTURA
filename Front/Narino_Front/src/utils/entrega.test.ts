import { describe, expect, it } from 'vitest'

import { lugarDe, totalesDeEntrega } from '@/utils/entrega'
import type { QuoteGroup } from '@/types'

describe('utils/entrega', () => {
  it('el lugar de una dirección: municipio y departamento, una sola vez si se llaman igual, o el código', () => {
    const lugar = { code: '52001', name: 'Pasto', department_code: '52', department_name: 'Nariño' }
    expect(lugarDe({ municipality: '52001', place: lugar })).toBe('Pasto, Nariño')
    expect(lugarDe({ municipality: '11001', place: { ...lugar, name: 'Bogotá, D.C.', department_name: 'Bogotá, D.C.' } })).toBe(
      'Bogotá, D.C.',
    )
    expect(lugarDe({ municipality: '99999', place: null })).toBe('99999')
  })

  it('suma en centavos: sin errores de coma flotante', () => {
    const grupo = (artist_id: string, cost: string): QuoteGroup => ({
      artist_id,
      artist_name: artist_id,
      items: [],
      subtotal: '0.10',
      dispatch_days: 1,
      options: [{ method: 'ENVIO', available: true, cost, zone: 'LOCAL', reason: '' }],
      selected: null,
      shipping_cost: null,
    })
    const quote = { groups: [grupo('a', '0.10'), grupo('b', '0.20')], items_total: '0.20', shipping_total: null, total: null }
    expect(totalesDeEntrega(quote, {})).toEqual({ items: '0.20', shipping: '0.30', total: '0.50' })
  })
})
