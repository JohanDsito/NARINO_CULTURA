import { describe, expect, it } from 'vitest'

import { elegida, lugarDe, soloDePrueba, totalesDeEntrega } from '@/utils/entrega'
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

  it('la entrega elegida: la de la persona; si no, la que ya tiene la orden; si no, la única disponible', () => {
    const grupo = (selected: QuoteGroup['selected'], envio = true): QuoteGroup => ({
      artist_id: 'ar1',
      artist_name: 'Ana',
      items: [],
      subtotal: '100.00',
      dispatch_days: 3,
      options: [
        { method: 'ENVIO', available: envio, cost: envio ? '10.00' : null, zone: envio ? 'LOCAL' : '', reason: '' },
        { method: 'RECOGER', available: true, cost: '0.00', zone: '', reason: '' },
      ],
      selected,
      shipping_cost: null,
      pilot_test: false,
    })
    expect(elegida(grupo(null), {})).toBeNull()
    expect(elegida(grupo('RECOGER'), {})).toBe('RECOGER')
    expect(elegida(grupo('RECOGER'), { ar1: 'ENVIO' })).toBe('ENVIO')
    // La que tenía ya no está: queda la única disponible
    expect(elegida(grupo('ENVIO', false), {})).toBe('RECOGER')
    expect(elegida(grupo(null, false), { ar1: 'ENVIO' })).toBe('RECOGER')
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
      pilot_test: false,
    })
    const quote = { groups: [grupo('a', '0.10'), grupo('b', '0.20')], items_total: '0.20', shipping_total: null, total: null }
    expect(totalesDeEntrega(quote, {})).toEqual({ items: '0.20', shipping: '0.30', total: '0.50' })
  })

  it('solo de prueba: cuando todos los grupos son obras de prueba del piloto, y nunca sin grupos', () => {
    const grupo = (pilot_test: boolean): QuoteGroup => ({
      artist_id: 'ar1',
      artist_name: 'Ana',
      items: [],
      subtotal: '0',
      dispatch_days: 1,
      options: [],
      selected: null,
      shipping_cost: null,
      pilot_test,
    })
    expect(soloDePrueba([])).toBe(false)
    expect(soloDePrueba([grupo(true)])).toBe(true)
    expect(soloDePrueba([grupo(true), grupo(false)])).toBe(false)
  })
})
