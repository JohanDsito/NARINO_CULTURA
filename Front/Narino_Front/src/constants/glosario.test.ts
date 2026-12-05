import { readFileSync } from 'node:fs'
import { resolve } from 'node:path'

import { describe, expect, it } from 'vitest'

import {
  ARTWORK_STATUS,
  AUCTION_STATUS,
  ORDER_STATUS_LABELS,
  PAYOUT_STATUS,
  PROFILE_TYPES,
  RECOMMENDATION_REASONS,
  ROLE_LABELS,
  SHIPMENT_STATUS,
  ZONE_LABELS,
  profileType,
  recommendationReason,
  shipmentStatus,
} from '@/constants/labels'
import { TEXTOS_CUENTA } from '@/constants/textos-cuenta'
import { TEXTOS_ENTREGA } from '@/constants/textos-entrega'
import { TEXTOS_RECLAMO } from '@/constants/textos-reclamo'
import { TEXTOS_PERFIL } from '@/constants/textos-perfil'
import { TEXTOS_SUBASTA } from '@/constants/textos-subasta'
import { normalizeUserRole } from '@/types'

// docs/GLOSARIO.md es la fuente de las etiquetas: la web y la app tienen una prueba que lo verifica.
const doc = readFileSync(resolve(__dirname, '../../../../docs/GLOSARIO.md'), 'utf-8')

const filas = doc
  .split('\n')
  .filter((linea) => linea.startsWith('| ') && !linea.startsWith('| Objeto') && !linea.startsWith('|---'))
  .map((linea) => linea.split('|').slice(1, -1).map((celda) => celda.trim()))

const porObjeto = (objeto: string) => filas.filter(([o]) => o === objeto)

describe('glosario de estados (docs/GLOSARIO.md)', () => {
  it('el documento trae los 37 valores', () => {
    expect(filas).toHaveLength(37)
  })

  it('las obras usan la etiqueta y el plural del glosario', () => {
    const filasObra = porObjeto('Obra')
    expect(Object.keys(ARTWORK_STATUS).sort()).toEqual(filasObra.map(([, valor]) => valor).sort())
    for (const [, valor, etiqueta, plural] of filasObra) {
      expect(ARTWORK_STATUS[valor]).toMatchObject({ label: etiqueta, plural })
    }
  })

  it('las subastas usan la etiqueta y el plural del glosario', () => {
    const filasSubasta = porObjeto('Subasta')
    expect(Object.keys(AUCTION_STATUS).sort()).toEqual(filasSubasta.map(([, valor]) => valor).sort())
    for (const [, valor, etiqueta, plural] of filasSubasta) {
      expect(AUCTION_STATUS[valor]).toEqual({ label: etiqueta, plural })
    }
  })

  it('los pedidos usan la etiqueta y el plural del glosario', () => {
    const filasPedido = porObjeto('Pedido')
    expect(Object.keys(ORDER_STATUS_LABELS).sort()).toEqual(filasPedido.map(([, valor]) => valor).sort())
    for (const [, valor, etiqueta, plural] of filasPedido) {
      expect(ORDER_STATUS_LABELS[valor]).toMatchObject({ label: etiqueta, plural })
    }
  })

  it('las liquidaciones usan la etiqueta y el plural del glosario', () => {
    const filasLiquidacion = porObjeto('Liquidación')
    expect(Object.keys(PAYOUT_STATUS).sort()).toEqual(filasLiquidacion.map(([, valor]) => valor).sort())
    for (const [, valor, etiqueta, plural] of filasLiquidacion) {
      expect(PAYOUT_STATUS[valor]).toMatchObject({ label: etiqueta, plural })
    }
  })

  it('los envíos usan la etiqueta y el plural del glosario, y uno desconocido se muestra tal cual (V-0037)', () => {
    const filasEnvio = porObjeto('Envío')
    expect(Object.keys(SHIPMENT_STATUS).sort()).toEqual(filasEnvio.map(([, valor]) => valor).sort())
    for (const [, valor, etiqueta, plural] of filasEnvio) {
      expect(shipmentStatus(valor)).toMatchObject({ label: etiqueta, plural })
    }
    expect(shipmentStatus('INVENTADO')).toMatchObject({ label: 'INVENTADO', plural: 'INVENTADO' })
  })

  it('los textos de la entrega son los de su sección (V-0037)', () => {
    const inicio = doc.indexOf('## Textos de la entrega')
    const seccion = doc.slice(inicio, doc.indexOf('\n## ', inicio))
    const textos = Object.fromEntries([...seccion.matchAll(/^- `(\w+)`: «(.+)»$/gm)].map(([, clave, texto]) => [clave, texto]))
    expect(textos).toEqual(TEXTOS_ENTREGA)
  })

  it('las zonas de envío son las de su sección (V-0037)', () => {
    const inicio = doc.indexOf('## Zonas de envío')
    const seccion = doc.slice(inicio, doc.indexOf('\n## ', inicio))
    const zonas = Object.fromEntries([...seccion.matchAll(/^- `(\w+)`: «(.+)»$/gm)].map(([, clave, texto]) => [clave, texto]))
    expect(zonas).toEqual(ZONE_LABELS)
  })

  it('los textos de los reclamos son los de su sección (V-0037, F)', () => {
    const inicio = doc.indexOf('## Textos de los reclamos')
    const seccion = doc.slice(inicio, doc.indexOf('\n## ', inicio))
    const textos = Object.fromEntries([...seccion.matchAll(/^- `(\w+)`: «(.+)»$/gm)].map(([, clave, texto]) => [clave, texto]))
    expect(textos).toEqual(TEXTOS_RECLAMO)
  })

  it('los tipos de perfil usan la etiqueta del glosario y uno desconocido es «Creador individual»', () => {
    const filasPerfil = porObjeto('Perfil')
    expect(Object.keys(PROFILE_TYPES).sort()).toEqual(filasPerfil.map(([, valor]) => valor).sort())
    for (const [, valor, etiqueta] of filasPerfil) {
      expect(profileType(valor)).toBe(etiqueta)
    }
    expect(profileType('INVENTADO')).toBe('Creador individual')
  })

  it('los motivos de las recomendaciones usan la etiqueta del glosario', () => {
    const filasMotivo = porObjeto('Recomendación')
    expect(Object.keys(RECOMMENDATION_REASONS).sort()).toEqual(filasMotivo.map(([, valor]) => valor).sort())
    for (const [, valor, etiqueta] of filasMotivo) {
      expect(recommendationReason(valor)).toBe(etiqueta)
    }
    expect(recommendationReason('OTRO')).toBe('Recomendado')
  })

  it('los roles usan la etiqueta del glosario', () => {
    const filasRol = porObjeto('Rol')
    expect(Object.keys(ROLE_LABELS)).toHaveLength(filasRol.length)
    for (const [, valor, etiqueta] of filasRol) {
      expect(ROLE_LABELS[normalizeUserRole(valor)]).toBe(etiqueta)
    }
  })

  it('los textos del pago de subastas son los de su sección (#508)', () => {
    // Hasta el título siguiente: así no depende de qué sección venga después
    const inicio = doc.indexOf('## Textos del pago de subastas')
    const seccion = doc.slice(inicio, doc.indexOf('\n## ', inicio))
    const textos = Object.fromEntries([...seccion.matchAll(/^- `(\w+)`: «(.+)»$/gm)].map(([, clave, texto]) => [clave, texto]))
    expect(textos).toEqual(TEXTOS_SUBASTA)
  })

  it('los textos de la cuenta son los de la sección «Textos de la cuenta»', () => {
    const seccion = doc.slice(doc.indexOf('## Textos de la cuenta'))
    const textos = Object.fromEntries([...seccion.matchAll(/^- `(\w+)`: «(.+)»$/gm)].map(([, clave, texto]) => [clave, texto]))
    expect(textos).toEqual(TEXTOS_CUENTA)
    for (const texto of Object.values(TEXTOS_CUENTA)) expect(texto).not.toMatch(/token/i)
  })

  it('los textos del perfil son los de la sección «Textos del perfil y el contacto» (#512)', () => {
    const seccion = doc.slice(doc.indexOf('## Textos del perfil y el contacto'), doc.indexOf('## Textos de la cuenta'))
    const textos = Object.fromEntries([...seccion.matchAll(/^- `(\w+)`: «(.+)»$/gm)].map(([, clave, texto]) => [clave, texto]))
    expect(textos).toEqual(TEXTOS_PERFIL)
  })
})
