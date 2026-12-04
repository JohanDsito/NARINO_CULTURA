import { TEXTOS_ENTREGA } from '@/constants/textos-entrega'
import type { Shipment } from '@/types'

/**
 * La entrega de una compra de prueba del piloto (V-0037, I): no se entrega nada, así que no lleva plazo, punto de
 * entrega, código, «Recibí mi obra» ni «Tengo un problema».
 */
export function EnvioDePrueba({ shipment: envio }: { shipment: Shipment }) {
  return (
    <li className="space-y-1 p-4 text-sm">
      <p className="font-medium text-text-primary">{envio.artist_name}</p>
      <p className="text-text-secondary">{TEXTOS_ENTREGA.obraDePrueba}</p>
    </li>
  )
}
