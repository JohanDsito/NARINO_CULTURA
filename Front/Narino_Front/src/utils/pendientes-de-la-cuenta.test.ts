import { describe, expect, it } from 'vitest'
import { AxiosError, type AxiosResponse } from 'axios'

import { pendientesDeLaCuenta } from '@/utils/pendientes-de-la-cuenta'

const error = (data: unknown) =>
  new AxiosError('fail', 'ERR', undefined, undefined, { status: 409, data } as AxiosResponse)

describe('pendientesDeLaCuenta (V-0037)', () => {
  it('toma la lista del 409 pending_items', () => {
    expect(pendientesDeLaCuenta(error({ code: 'pending_items', pending: ['Tienes 1 reclamo abierto.'] }))).toEqual([
      'Tienes 1 reclamo abierto.',
    ])
  })

  it('sin lista, vacía; otro código u otro error, null', () => {
    expect(pendientesDeLaCuenta(error({ code: 'pending_items' }))).toEqual([])
    expect(pendientesDeLaCuenta(error({ code: 'last_admin' }))).toBeNull()
    expect(pendientesDeLaCuenta(error(undefined))).toBeNull()
    expect(pendientesDeLaCuenta(new Error('x'))).toBeNull()
  })
})
