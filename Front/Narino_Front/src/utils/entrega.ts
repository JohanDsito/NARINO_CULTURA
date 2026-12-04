import { format } from 'date-fns'
import { es } from 'date-fns/locale'

import type { Address, DeliveryMethod, Quote, QuoteGroup } from '@/types'

// La entrega de las compras (V-0037): lo que comparten el carrito, «Mis direcciones» y la orden.

export const ADDRESSES_QUERY_KEY = ['addresses'] as const
export const DIVIPOLA_QUERY_KEY = ['divipola'] as const
export const SHIPPING_SETTINGS_QUERY_KEY = ['shipping-settings', 'me'] as const

/** «Pasto, Nariño»; si el municipio se llama como su departamento («Bogotá, D.C.»), una vez. Sin lugar, el código. */
export function lugarDe(address: Pick<Address, 'place' | 'municipality'>): string {
  const lugar = address.place
  if (!lugar) return address.municipality
  return lugar.name === lugar.department_name ? lugar.name : `${lugar.name}, ${lugar.department_name}`
}

/** La dirección que se usa: la elegida si sigue existiendo; si no, la principal (o la primera). */
export function direccionVigente(direcciones: Address[], elegida: string | null): Address | null {
  return direcciones.find((d) => d.id === elegida) ?? direcciones.find((d) => d.is_default) ?? direcciones[0] ?? null
}

/**
 * La forma de entrega de un artista: la que eligió la persona si sigue disponible; si no, la que ya tiene la orden
 * (`selected`, al cambiar la entrega de una orden); si hay una sola disponible, esa. Igual que en la app.
 */
/** Todo es de prueba del piloto (V-0037, I): se recoge en el punto de prueba y no hace falta elegir una dirección. */
export function soloDePrueba(grupos: QuoteGroup[]): boolean {
  return grupos.length > 0 && grupos.every((g) => g.pilot_test)
}

export function elegida(grupo: QuoteGroup, elecciones: Record<string, DeliveryMethod>): DeliveryMethod | null {
  const disponibles = grupo.options.filter((o) => o.available)
  for (const metodo of [elecciones[grupo.artist_id], grupo.selected]) {
    if (metodo && disponibles.some((o) => o.method === metodo)) return metodo
  }
  return disponibles.length === 1 ? disponibles[0].method : null
}

const centavos = (monto: string) => Math.round(Number(monto) * 100)
const pesos = (cents: number) => (cents / 100).toFixed(2)

/**
 * Obras, envío y total de una cotización con las formas elegidas, en el formato del backend ("115000.00"): el total
 * va como `expected_total` y el backend responde 409 si ya no es ese. Sin todas elegidas, envío y total son `null`.
 */
export function totalesDeEntrega(quote: Quote, elecciones: Record<string, DeliveryMethod>) {
  let envio = 0
  for (const grupo of quote.groups) {
    const metodo = elegida(grupo, elecciones)
    if (metodo === null) return { items: quote.items_total, shipping: null, total: null }
    envio += centavos(grupo.options.find((o) => o.method === metodo)!.cost!)
  }
  return { items: quote.items_total, shipping: pesos(envio), total: pesos(centavos(quote.items_total) + envio) }
}

/** «4 de diciembre». Se toma solo el día (en Colombia, como lo manda el backend) y se lee al mediodía: así la zona
 * horaria del navegador no lo corre al día anterior. */
export const dia = (iso: string) => format(new Date(`${iso.slice(0, 10)}T12:00:00`), "d 'de' MMMM", { locale: es })
