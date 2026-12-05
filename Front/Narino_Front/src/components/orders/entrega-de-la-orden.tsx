import { useState } from 'react'
import { keepPreviousData, useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { toast } from 'sonner'

import { changedTotal, getAddresses, quoteOrder, setOrderDelivery } from '@/api/shipping.api'
import { DireccionDeEntrega } from '@/components/shipping/direccion-de-entrega'
import { EntregaDeArtista } from '@/components/shipping/entrega-de-artista'
import { Button } from '@/components/ui/button'
import { Card } from '@/components/ui/card'
import { TEXTOS_ENTREGA } from '@/constants/textos-entrega'
import type { DeliveryMethod, Order } from '@/types'
import { formatCurrency } from '@/utils'
import { getApiErrorMessage } from '@/utils/apiError'
import { ADDRESSES_QUERY_KEY, direccionVigente, elegida, soloDePrueba, totalesDeEntrega } from '@/utils/entrega'

/**
 * La entrega de una orden por pagar que no la eligió en el carrito: una subasta ganada o una compra de antes de la
 * 1.15.0. Sin ella no se puede pagar. La de una subasta se puede cambiar mientras no se haya abierto el pago.
 */
export function EntregaDeLaOrden({ order }: { order: Order }) {
  const queryClient = useQueryClient()
  const tieneEntrega = order.shipments.length > 0
  const [abierta, setAbierta] = useState(!tieneEntrega)
  const [direccionElegida, setDireccionElegida] = useState<string | null>(null)
  const [elecciones, setElecciones] = useState<Record<string, DeliveryMethod>>({})

  const direcciones = useQuery({ queryKey: ADDRESSES_QUERY_KEY, queryFn: getAddresses, enabled: abierta })
  const lista = direcciones.data ?? []
  const direccion = direccionVigente(lista, direccionElegida)
  const cotizacion = useQuery({
    queryKey: ['order-quote', order.id, direccion?.id ?? null],
    queryFn: () => quoteOrder(order.id, { address_id: direccion?.id ?? null }),
    enabled: abierta && direcciones.isSuccess,
    placeholderData: keepPreviousData,
  })
  const grupos = cotizacion.data?.groups ?? []
  const totales = cotizacion.data ? totalesDeEntrega(cotizacion.data, elecciones) : null
  const conEnvio = grupos.some((g) => elegida(g, elecciones) === 'ENVIO')

  const guardar = useMutation({
    mutationFn: () =>
      setOrderDelivery(order.id, {
        address_id: conEnvio ? direccion!.id : null,
        deliveries: grupos.map((g) => ({ artist_id: g.artist_id, method: elegida(g, elecciones)! })),
        expected_total: totales!.total!,
      }),
    onSuccess: async (actualizada) => {
      queryClient.setQueryData(['order', order.id], actualizada)
      await queryClient.invalidateQueries({ queryKey: ['orders'] })
      setAbierta(false)
      toast.success('Guardamos la entrega. Ya puedes pagar.')
    },
    onError: (error) => {
      const nuevo = changedTotal(error)
      if (nuevo === null) {
        toast.error(getApiErrorMessage(error))
        return
      }
      toast.error(`El total cambió a ${formatCurrency(nuevo)}. Revísalo y vuelve a guardar.`)
      void queryClient.invalidateQueries({ queryKey: ['order-quote', order.id] })
    },
  })

  if (!abierta) {
    return (
      <div className="flex justify-end">
        <Button size="sm" variant="outline" onClick={() => setAbierta(true)}>
          Cambiar la entrega
        </Button>
      </div>
    )
  }

  const listo = totales?.total != null && !cotizacion.isFetching
  return (
    <Card className="space-y-4 p-5" id="entrega">
      <div>
        <h2 className="font-display text-[16px] font-bold text-text-primary">{TEXTOS_ENTREGA.eligeComoRecibir}</h2>
        <p className="text-sm text-text-secondary">El envío se suma al total de la orden. Después de elegirla, pagas.</p>
      </div>
      {soloDePrueba(grupos) ? null : (
        <DireccionDeEntrega
          direcciones={lista}
          direccion={direccion}
          isLoading={direcciones.isLoading}
          disabled={guardar.isPending}
          onChange={setDireccionElegida}
        />
      )}
      {cotizacion.isError ? (
        <div className="flex flex-col items-start gap-2">
          <p className="text-sm text-error">{getApiErrorMessage(cotizacion.error)}</p>
          <Button variant="secondary" size="sm" onClick={() => cotizacion.refetch()}>
            Reintentar
          </Button>
        </div>
      ) : (
        grupos.map((grupo) => (
          <EntregaDeArtista
            key={grupo.artist_id}
            grupo={grupo}
            metodo={elegida(grupo, elecciones)}
            disabled={guardar.isPending}
            onChange={(metodo) => setElecciones((antes) => ({ ...antes, [grupo.artist_id]: metodo }))}
          />
        ))
      )}
      <div className="flex flex-wrap items-center justify-end gap-3">
        {totales?.total != null && (
          <p className="text-sm text-text-secondary">
            Total con la entrega: <strong className="text-text-primary">{formatCurrency(totales.total)}</strong>
          </p>
        )}
        {tieneEntrega && (
          <Button size="sm" variant="outline" onClick={() => setAbierta(false)}>
            Cancelar
          </Button>
        )}
        <Button size="sm" disabled={!listo || guardar.isPending} onClick={() => guardar.mutate()}>
          {guardar.isPending ? 'Guardando…' : 'Guardar la entrega'}
        </Button>
      </div>
    </Card>
  )
}
