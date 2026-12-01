import { readFileSync } from 'node:fs'
import { resolve } from 'node:path'

import { describe, expect, it } from 'vitest'

import { LARGO, MONTO } from '@/constants/limites'

// La app tiene la misma tabla en Dart: si alguien cambia un límite en un solo lado, esta prueba falla.
const dart = readFileSync(resolve(__dirname, '../../../../narino_mobile/lib/core/constants/limites.dart'), 'utf-8')

// `dart format` puede partir la línea después del `=`
const constantes = new Map(
  [...dart.matchAll(/static const (\w+) =\s*(r?'[^']*'|\d+);/g)].map(([, nombre, valor]) =>
    [nombre, valor.startsWith('r') ? valor.slice(2, -1) : Number(valor)] as const,
  ),
)

describe('límites de los campos, iguales en la web y la app', () => {
  it('lee todas las constantes de la tabla de la app', () => {
    expect(constantes.size).toBe(dart.match(/static const /g)!.length)
  })

  it('cada largo de la web está en la app con el mismo valor, y la app no tiene otros', () => {
    const largosApp = [...constantes].filter(([nombre]) => !nombre.startsWith('monto') && !nombre.startsWith('mensaje'))
    expect(Object.fromEntries(largosApp)).toEqual(LARGO)
  })

  it('el monto máximo y sus mensajes son los mismos', () => {
    expect(constantes.get('montoMaximo')).toBe(MONTO.maximo)
    expect(constantes.get('mensajePrecioObraMaximo')).toBe(MONTO.mensajePrecioObraMaximo)
    expect(constantes.get('mensajePrecioBaseMaximo')).toBe(MONTO.mensajePrecioBaseMaximo)
    expect(constantes.get('mensajePujaMaxima')).toBe(MONTO.mensajePujaMaxima)
  })

  it('el monto máximo es el que cabe en DecimalField(max_digits=12, decimal_places=2)', () => {
    expect(MONTO.maximo).toBe(10 ** 10 - 1)
    expect(MONTO.mensajePrecioObraMaximo).toContain('$9.999.999.999')
  })

  it('los mensajes de monto van todos sin punto final, como el del mínimo', () => {
    const mensajes = Object.entries(MONTO).filter(([clave]) => clave.startsWith('mensaje'))
    expect(mensajes).toHaveLength(4)
    for (const [clave, mensaje] of mensajes) expect(mensaje, clave).not.toMatch(/\.$/)
  })
})
