import { z } from 'zod'

import type { Artwork } from '@/types'

// Medidas de la obra para el envío (V-0037). Son opcionales: `DecimalField(max_digits=6)` con un decimal los
// centímetros (hasta 99999,9) y dos el peso (hasta 9999,99). Se aceptan con coma o con punto.

const CM = /^\d{1,5}([.,]\d)?$/
const KG = /^\d{1,4}([.,]\d{1,2})?$/

const medida = (formato: RegExp, mensaje: string) =>
  z
    .string()
    .trim()
    .refine((v) => v === '' || formato.test(v), mensaje)
    .refine((v) => v === '' || Number(v.replace(',', '.')) > 0, 'Debe ser mayor que 0.')

const MENSAJE_CM = 'Escribe los centímetros con un decimal como máximo (ej.: 60 o 60,5).'

export const medidasSchema = z.object({
  height_cm: medida(CM, MENSAJE_CM),
  width_cm: medida(CM, MENSAJE_CM),
  depth_cm: medida(CM, MENSAJE_CM),
  weight_kg: medida(KG, 'Escribe los kilos con dos decimales como máximo (ej.: 2 o 2,35).'),
  is_fragile: z.boolean(),
})

export type Medidas = z.infer<typeof medidasSchema>

export const MEDIDAS_VACIAS: Medidas = { height_cm: '', width_cm: '', depth_cm: '', weight_kg: '', is_fragile: false }

const CAMPOS = ['height_cm', 'width_cm', 'depth_cm', 'weight_kg'] as const

/** "60.0" → "60"; "2.35" → "2,35": como la persona la escribiría. */
const aTexto = (valor: string | null | undefined) => (valor ? String(Number(valor)).replace('.', ',') : '')

export function medidasDe(artwork: Artwork): Medidas {
  return {
    height_cm: aTexto(artwork.height_cm),
    width_cm: aTexto(artwork.width_cm),
    depth_cm: aTexto(artwork.depth_cm),
    weight_kg: aTexto(artwork.weight_kg),
    is_fragile: artwork.is_fragile ?? false,
  }
}

/** Lo que va al backend: cada medida como número con punto, o `null` si quedó vacía (en el multipart, ''). */
export function medidasPayload(valores: Medidas): MedidasPayload {
  const payload: MedidasPayload = { is_fragile: valores.is_fragile }
  for (const campo of CAMPOS) payload[campo] = valores[campo] ? valores[campo].replace(',', '.') : null
  return payload
}

export interface MedidasPayload {
  height_cm?: string | null
  width_cm?: string | null
  depth_cm?: string | null
  weight_kg?: string | null
  is_fragile?: boolean
}
