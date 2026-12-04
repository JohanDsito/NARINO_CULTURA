import { describe, expect, it } from 'vitest'

import { makeArtwork } from '@/test/fixtures'
import { MEDIDAS_VACIAS, medidasDe, medidasPayload, medidasSchema } from '@/utils/medidas'

const errores = (valores: Partial<typeof MEDIDAS_VACIAS>) => {
  const r = medidasSchema.safeParse({ ...MEDIDAS_VACIAS, ...valores })
  return r.success ? {} : Object.fromEntries(r.error.issues.map((i) => [i.path[0], i.message]))
}

describe('utils/medidas', () => {
  it('opcionales; con coma o punto; un decimal los centímetros y dos el peso; mayores que 0', () => {
    expect(errores({})).toEqual({})
    expect(errores({ height_cm: '60,5', width_cm: '40.5', depth_cm: '3', weight_kg: '2,35' })).toEqual({})
    expect(errores({ height_cm: '60,55' })).toEqual({ height_cm: 'Escribe los centímetros con un decimal como máximo (ej.: 60 o 60,5).' })
    expect(errores({ width_cm: '123456' })).toHaveProperty('width_cm')
    expect(errores({ weight_kg: '2,355' })).toEqual({ weight_kg: 'Escribe los kilos con dos decimales como máximo (ej.: 2 o 2,35).' })
    expect(errores({ depth_cm: '0' })).toEqual({ depth_cm: 'Debe ser mayor que 0.' })
  })

  it('de la obra al formulario (como se escriben) y del formulario al backend (con punto; vacía es null)', () => {
    expect(medidasDe(makeArtwork())).toEqual(MEDIDAS_VACIAS)
    const conMedidas = makeArtwork({ height_cm: '60.0', width_cm: '40.5', depth_cm: null, weight_kg: '2.35', is_fragile: true })
    const valores = medidasDe(conMedidas)
    expect(valores).toEqual({ height_cm: '60', width_cm: '40,5', depth_cm: '', weight_kg: '2,35', is_fragile: true })
    expect(medidasPayload(valores)).toEqual({ height_cm: '60', width_cm: '40.5', depth_cm: null, weight_kg: '2.35', is_fragile: true })
  })
})
