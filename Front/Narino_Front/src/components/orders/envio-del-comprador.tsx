import { useState } from 'react'
import { useMutation, useQueryClient } from '@tanstack/react-query'
import { toast } from 'sonner'

import { confirmReceived } from '@/api/shipping.api'
import { Button } from '@/components/ui/button'
import { ConfirmDialog } from '@/components/ui/confirm-dialog'
import { shipmentStatus } from '@/constants/labels'
import { TEXTOS_ENTREGA } from '@/constants/textos-entrega'
import { TEXTOS_RECLAMO } from '@/constants/textos-reclamo'
import { ReclamoDelComprador } from '@/components/reclamos/reclamo-del-comprador'
import { TengoUnProblema } from '@/components/reclamos/tengo-un-problema'
import type { Shipment } from '@/types'
import { formatCurrency } from '@/utils'
import { getApiErrorMessage } from '@/utils/apiError'
import { dia } from '@/utils/entrega'
import { isHttpUrl } from '@/utils/safeUrl'

const CONFIRMADA_POR: Record<string, string> = {
  COMPRADOR: 'Confirmaste que la recibiste.',
  ARTISTA: 'El artista confirmó la entrega con tu código.',
  AUTOMATICA: 'La dimos por entregada: pasó el plazo sin que nos dijeras nada.',
}

/** La entrega de lo que compraste a un artista: el estado, la guía o el punto de entrega, y «Recibí mi obra». */
export function EnvioDelComprador({ shipment: envio }: { shipment: Shipment }) {
  const queryClient = useQueryClient()
  const [confirmando, setConfirmando] = useState(false)
  const recibi = useMutation({
    mutationFn: () => confirmReceived(envio.id),
    onSuccess: async () => {
      setConfirmando(false)
      await Promise.all([
        queryClient.invalidateQueries({ queryKey: ['order'] }),
        queryClient.invalidateQueries({ queryKey: ['orders'] }),
      ])
      toast.success('¡Gracias! Confirmamos que recibiste tu obra.')
    },
    onError: (error) => {
      setConfirmando(false)
      toast.error(getApiErrorMessage(error))
    },
  })

  const estado = shipmentStatus(envio.status)
  const porEnvio = envio.method === 'ENVIO'
  const costo = Number(envio.cost) === 0 ? TEXTOS_ENTREGA.gratis : formatCurrency(envio.cost)
  const seguimiento = isHttpUrl(envio.tracking_url) ? envio.tracking_url : ''
  const comprobante = isHttpUrl(envio.proof_image_url) ? envio.proof_image_url : ''
  const puedeConfirmar = envio.status === 'ENVIADO' || envio.status === 'LISTO_PARA_RECOGER'
  // El código solo sirve mientras el artista la prepara o la tiene lista: no en un reclamo ni cancelada
  const conCodigo = envio.status === 'POR_DESPACHAR' || envio.status === 'LISTO_PARA_RECOGER'

  return (
    <li className="space-y-2 p-4 text-sm">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <p className="font-medium text-text-primary">
          {envio.artist_name} · {porEnvio ? TEXTOS_ENTREGA.envioTransportadora : TEXTOS_ENTREGA.recogerEnPersona} · {costo}
        </p>
        {/* Con un reclamo, su insignia dice en qué va: la del envío diría «Cancelado» de una obra que sí recibió */}
        {!envio.claim && (
          <span className={`rounded-tag px-2.5 py-0.5 text-[11px] font-medium ${estado.color}`}>{estado.label}</span>
        )}
      </div>

      {porEnvio ? (
        <p className="text-text-secondary">
          Para {envio.recipient_name} · {envio.address_line}
          {envio.neighborhood && `, ${envio.neighborhood}`} · {envio.municipality_name}, {envio.department_name}
        </p>
      ) : (
        envio.pickup_address && (
          <p className="text-text-secondary">
            Recoges en {envio.pickup_address}
            {envio.pickup_schedule && ` · ${envio.pickup_schedule}`}
          </p>
        )
      )}

      {envio.status === 'POR_DESPACHAR' && envio.dispatch_due_date && (
        <p className="text-text-secondary">
          {porEnvio ? 'El artista la despacha' : 'El artista la tiene lista'} a más tardar el {dia(envio.dispatch_due_date)}.
        </p>
      )}

      {!porEnvio && envio.pickup_code && conCodigo && (
        <p className="rounded-input bg-bg-subtle p-3 text-text-primary">
          {TEXTOS_ENTREGA.codigoDeEntrega}: <strong className="font-mono text-base tracking-widest">{envio.pickup_code}</strong>
          <span className="block text-[13px] text-text-secondary">
            Muéstraselo al artista cuando recojas tu obra. No lo compartas antes.
          </span>
        </p>
      )}

      {envio.carrier && (
        <p className="text-text-secondary">
          {envio.carrier_display} · guía {envio.tracking_number}
          {envio.shipped_at && ` · enviada el ${dia(envio.shipped_at)}`}
          {seguimiento && (
            <>
              {' · '}
              <a href={seguimiento} target="_blank" rel="noopener noreferrer" className="text-azul underline">
                Seguir el envío
              </a>
            </>
          )}
          {comprobante && (
            <>
              {' · '}
              <a href={comprobante} target="_blank" rel="noopener noreferrer" className="text-azul underline">
                Ver comprobante
              </a>
            </>
          )}
        </p>
      )}

      {envio.delivered_at && (
        <p className="text-text-secondary">
          Entregada el {dia(envio.delivered_at)}. {CONFIRMADA_POR[envio.delivery_confirmed_by] ?? ''}
        </p>
      )}

      <ReclamoDelComprador envio={envio} />
      <TengoUnProblema envio={envio} />

      {puedeConfirmar && (
        <div className="flex justify-end">
          <Button size="sm" disabled={recibi.isPending} onClick={() => setConfirmando(true)}>
            {TEXTOS_ENTREGA.recibiMiObra}
          </Button>
        </div>
      )}
      <ConfirmDialog
        open={confirmando}
        title="¿Ya tienes tu obra?"
        description={`Confírmalo solo si te llegó y está bien. Si llegó dañada o no es la que compraste, no confirmes: usa «${TEXTOS_RECLAMO.tengoUnProblema}».`}
        confirmLabel={TEXTOS_ENTREGA.recibiMiObra}
        isPending={recibi.isPending}
        onCancel={() => setConfirmando(false)}
        onConfirm={() => recibi.mutate()}
      />
    </li>
  )
}
