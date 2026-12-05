import { useState } from 'react'
import { keepPreviousData, useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { useNavigate } from 'react-router-dom'
import { CreditCard, ShoppingCart, Trash2 } from 'lucide-react'
import { toast } from 'sonner'

import { checkout, getServerCart, removeCartItem } from '@/api/marketplace.api'
import { changedTotal, getAddresses, quoteCart } from '@/api/shipping.api'
import { PageShell } from '@/components/layout/page-shell'
import { DireccionDeEntrega } from '@/components/shipping/direccion-de-entrega'
import { EntregaDeArtista } from '@/components/shipping/entrega-de-artista'
import { Button } from '@/components/ui/button'
import { ROUTES } from '@/constants/routes'
import { TEXTOS_ENTREGA } from '@/constants/textos-entrega'
import { useStartPayment } from '@/hooks/useStartPayment'
import type { DeliveryMethod } from '@/types'
import { formatCurrency } from '@/utils'
import { getApiErrorMessage } from '@/utils/apiError'
import { ADDRESSES_QUERY_KEY, direccionVigente, elegida, soloDePrueba, totalesDeEntrega } from '@/utils/entrega'

export default function CheckoutPage() {
  const navigate = useNavigate()
  const queryClient = useQueryClient()
  const startPayment = useStartPayment()
  const [direccionElegida, setDireccionElegida] = useState<string | null>(null)
  const [elecciones, setElecciones] = useState<Record<string, DeliveryMethod>>({})

  const { data: cart, isLoading, isError, refetch } = useQuery({
    queryKey: ['server-cart'],
    queryFn: () => getServerCart(),
    staleTime: 30 * 1000,
  })
  const items = cart?.items ?? []

  const direcciones = useQuery({ queryKey: ADDRESSES_QUERY_KEY, queryFn: getAddresses, enabled: items.length > 0 })
  const lista = direcciones.data ?? []
  const direccion = direccionVigente(lista, direccionElegida)

  const cotizacion = useQuery({
    queryKey: ['cart-quote', direccion?.id ?? null, items.map((i) => i.id).join(',')],
    queryFn: () => quoteCart({ address_id: direccion?.id ?? null }),
    enabled: items.length > 0 && direcciones.isSuccess,
    placeholderData: keepPreviousData,
  })
  const grupos = cotizacion.data?.groups ?? []
  const totales = cotizacion.data ? totalesDeEntrega(cotizacion.data, elecciones) : null
  const conEnvio = grupos.some((g) => elegida(g, elecciones) === 'ENVIO')

  const checkoutMutation = useMutation({
    mutationFn: () =>
      checkout({
        address_id: conEnvio ? direccion!.id : null,
        deliveries: grupos.map((g) => ({ artist_id: g.artist_id, method: elegida(g, elecciones)! })),
        expected_total: totales!.total!,
      }),
    onSuccess: (data) => {
      // La orden queda PENDIENTE y el carrito vacío; el pago se hace en Wompi
      void queryClient.invalidateQueries({ queryKey: ['server-cart'] })
      void queryClient.invalidateQueries({ queryKey: ['orders'] })
      toast.success(`Orden #${data.order_id.slice(0, 8).toUpperCase()} creada`)
      startPayment.mutate(data.order_id)
    },
    onError: (error) => {
      const nuevo = changedTotal(error)
      if (nuevo === null) {
        toast.error(getApiErrorMessage(error))
        return
      }
      // Un artista cambió su tarifa o una obra su precio: se vuelve a cotizar para que la persona vea el total nuevo
      toast.error(`El total cambió a ${formatCurrency(nuevo)}. Revísalo y vuelve a pagar.`)
      void queryClient.invalidateQueries({ queryKey: ['server-cart'] })
      void queryClient.invalidateQueries({ queryKey: ['cart-quote'] })
    },
  })

  const removeMutation = useMutation({
    mutationFn: (artworkId: string) => removeCartItem(artworkId),
    onSuccess: () => {
      toast.success('Obra quitada del carrito')
      return queryClient.invalidateQueries({ queryKey: ['server-cart'] })
    },
    onError: (error) => toast.error(getApiErrorMessage(error)),
  })

  const isProcessing = checkoutMutation.isPending || startPayment.isPending
  const listo = totales?.total != null && (!conEnvio || direccion !== null) && !cotizacion.isFetching
  const falta = !totales
    ? 'Calculando la entrega…'
    : totales.total == null
      ? 'Elige cómo recibir las obras de cada artista.'
      : null

  return (
    <div className="min-h-screen pt-16">
      <PageShell eyebrow="Tienda" accent="naranja" title="Tu carrito" subtitle="Revisa tu orden antes de pagar" />

      <div className="mx-auto max-w-3xl px-6 py-8">
        {isLoading ? (
          <div className="space-y-4">
            {Array.from({ length: 2 }).map((_, i) => (
              <div key={i} className="rounded-card border border-border bg-bg-card animate-pulse h-20" />
            ))}
          </div>
        ) : isError ? (
          <div className="flex flex-col items-center gap-3 py-24 text-text-muted">
            <p className="font-body text-sm">No pudimos cargar tu carrito.</p>
            <Button variant="secondary" size="sm" onClick={() => refetch()}>
              Reintentar
            </Button>
          </div>
        ) : items.length === 0 ? (
          <div className="flex flex-col items-center gap-4 py-24 text-text-muted">
            <ShoppingCart size={48} className="opacity-30" />
            <p className="font-body text-sm">Tu carrito está vacío.</p>
            <Button variant="primary" onClick={() => navigate(ROUTES.ARTWORKS)}>
              Explorar obras
            </Button>
          </div>
        ) : (
          <div className="grid grid-cols-1 lg:grid-cols-3 gap-8">
            <div className="lg:col-span-2 space-y-8">
              <section className="space-y-3">
                <h2 className="font-display font-bold text-text-primary text-[18px] mb-4">
                  Obras en tu carrito ({items.length})
                </h2>
                {items.map((item) => (
                  <div
                    key={item.id}
                    className="flex items-center gap-4 rounded-card border border-border bg-bg-card p-4"
                  >
                    {item.artwork_image_url && (
                      <img
                        src={item.artwork_image_url}
                        alt=""
                        className="w-16 h-16 rounded-md object-cover flex-none"
                      />
                    )}
                    <div className="flex-1 min-w-0">
                      <p className="font-body font-semibold text-text-primary text-sm line-clamp-1">
                        {item.artwork_title ?? 'Obra'}
                      </p>
                      {item.artist_name && (
                        <p className="font-body text-text-muted text-[12px] line-clamp-1">
                          {item.artist_name}
                        </p>
                      )}
                    </div>
                    <p className="font-body font-bold text-naranja flex-none">
                      {formatCurrency(item.artwork_price)}
                    </p>
                    <Button
                      variant="ghost"
                      size="icon"
                      className="flex-none"
                      onClick={() => removeMutation.mutate(item.artwork)}
                      disabled={isProcessing || (removeMutation.isPending && removeMutation.variables === item.artwork)}
                      aria-label={`Quitar «${item.artwork_title ?? 'obra'}» del carrito`}
                    >
                      <Trash2 size={16} />
                    </Button>
                  </div>
                ))}
              </section>

              <section className="space-y-4" aria-labelledby="entrega">
                <h2 id="entrega" className="font-display font-bold text-text-primary text-[18px]">
                  {TEXTOS_ENTREGA.eligeComoRecibir}
                </h2>
                {soloDePrueba(grupos) ? null : (
                  <DireccionDeEntrega
                    direcciones={lista}
                    direccion={direccion}
                    isLoading={direcciones.isLoading}
                    disabled={isProcessing}
                    onChange={setDireccionElegida}
                  />
                )}

                {cotizacion.isError ? (
                  <div className="flex flex-col items-start gap-2 rounded-card border border-border p-4">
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
                      disabled={isProcessing}
                      onChange={(metodo) => setElecciones((antes) => ({ ...antes, [grupo.artist_id]: metodo }))}
                    />
                  ))
                )}
              </section>
            </div>

            {/* Resumen */}
            <div className="rounded-card border border-border bg-bg-card p-6 h-fit space-y-4">
              <h3 className="font-display font-bold text-text-primary text-[16px]">Resumen</h3>
              <dl className="space-y-2 text-sm">
                <div className="flex justify-between">
                  <dt className="text-text-muted">Obras</dt>
                  <dd className="text-text-primary">{totales ? formatCurrency(totales.items) : '—'}</dd>
                </div>
                <div className="flex justify-between">
                  <dt className="text-text-muted">Envío</dt>
                  <dd className="text-text-primary">
                    {totales?.shipping == null ? '—' : Number(totales.shipping) === 0 ? TEXTOS_ENTREGA.gratis : formatCurrency(totales.shipping)}
                  </dd>
                </div>
              </dl>
              <div className="flex justify-between items-center py-3 border-t border-border">
                <span className="font-body text-text-muted text-sm">Total</span>
                <span className="font-display font-extrabold text-naranja text-[22px]">
                  {totales?.total == null ? '—' : formatCurrency(totales.total)}
                </span>
              </div>
              {falta && <p className="text-[13px] text-text-secondary">{falta}</p>}
              <Button
                variant="primary"
                className="w-full gap-2"
                onClick={() => checkoutMutation.mutate()}
                disabled={isProcessing || !listo}
              >
                <CreditCard size={18} />
                {isProcessing ? 'Procesando…' : 'Pagar con Wompi'}
              </Button>
              <p className="font-body text-[11px] text-text-muted text-center">
                Serás redirigido a Wompi para completar el pago de forma segura. Las obras quedan
                reservadas para ti durante el plazo de pago.
              </p>
            </div>
          </div>
        )}
      </div>
    </div>
  )
}
