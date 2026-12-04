import { useState } from 'react'
import { Link, useParams } from 'react-router-dom'
import { useQuery } from '@tanstack/react-query'
import { ImageOff } from 'lucide-react'
import { format } from 'date-fns'
import { es } from 'date-fns/locale'

import { getOrder } from '@/api/marketplace.api'
import { OrderDetailSkeleton } from '@/components/layout/skeletons/order-detail-skeleton'
import { PageShell } from '@/components/layout/page-shell'
import { EntregaDeLaOrden } from '@/components/orders/entrega-de-la-orden'
import { EnvioDelComprador } from '@/components/orders/envio-del-comprador'
import { EnvioDePrueba } from '@/components/orders/envio-de-prueba'
import { OrderBadges } from '@/components/orders/order-badges'
import { OrderPaymentSection } from '@/components/orders/order-payment-section'
import { Button } from '@/components/ui/button'
import { Card } from '@/components/ui/card'
import { ROUTES } from '@/constants/routes'
import { useStartPayment } from '@/hooks/useStartPayment'
import { formatCurrency } from '@/utils'

/** Código corto de la orden, el mismo de "Mis pedidos" y de la app: #XXXXXXXX. */
function orderCode(id: string) {
  return `#${id.replace(/-/g, '').slice(0, 8).toUpperCase()}`
}

function BackToOrders() {
  return (
    <Link to={ROUTES.ORDERS} className="font-body text-sm text-naranja hover:underline">
      ← Volver a mis pedidos
    </Link>
  )
}

/** Detalle de una orden (`/orders/:id`): obras, total, estado y pago, igual que en la app. */
export default function OrderDetailPage() {
  const { id = '' } = useParams<{ id: string }>()
  const { data: order, isLoading, isError, refetch } = useQuery({
    queryKey: ['order', id],
    queryFn: () => getOrder(id),
  })
  const startPayment = useStartPayment()
  // Hora de referencia para el plazo, tomada al abrir la página (el render debe ser puro)
  const [now] = useState(() => Date.now())

  if (isLoading) return <OrderDetailSkeleton label="Cargando pedido…" />

  if (isError) {
    return (
      <div className="min-h-screen pt-24 flex flex-col items-center gap-4 text-text-muted">
        <p className="font-body text-sm">No pudimos cargar la orden.</p>
        <Button variant="secondary" size="sm" onClick={() => refetch()}>
          Reintentar
        </Button>
        <BackToOrders />
      </div>
    )
  }

  if (!order) {
    return (
      <div className="min-h-screen pt-24 flex flex-col items-center gap-4 text-text-muted">
        <p className="font-body text-sm">Esta orden no existe o no es tuya.</p>
        <BackToOrders />
      </div>
    )
  }

  const envios = order.shipments
  const dueAt = order.payment_due_at ? new Date(order.payment_due_at).getTime() : null
  const porPagar = order.status === 'PENDIENTE' && (dueAt === null || dueAt > now)

  return (
    <div className="min-h-screen pt-16">
      <PageShell
        eyebrow="Tienda"
        accent="naranja"
        title={`Orden ${orderCode(order.id)}`}
        subtitle={`Creada el ${format(new Date(order.created_at), "d 'de' MMMM yyyy", { locale: es })}`}
      />

      <div className="mx-auto max-w-4xl px-6 py-8 space-y-6">
        <BackToOrders />

        <Card className="p-5">
          <div className="flex flex-wrap items-center justify-between gap-4">
            <OrderBadges order={order} />
            <p className="font-display font-extrabold text-naranja text-[20px]">
              {formatCurrency(order.total_amount)}
            </p>
          </div>
          <OrderPaymentSection order={order} now={now} startPayment={startPayment} enDetalle />
        </Card>

        {/* La subasta ganada y la compra de antes de la 1.15.0 eligen la entrega aquí, antes de pagar (V-0037) */}
        {porPagar && (order.order_type === 'SUBASTA' || envios.length === 0) && <EntregaDeLaOrden order={order} />}

        {envios.length > 0 && (
          <section aria-labelledby="order-shipments-title">
            <h2 id="order-shipments-title" className="font-display text-[16px] font-bold text-text-primary mb-3">
              Entrega
            </h2>
            <Card>
              <ul className="divide-y divide-border">
                {envios.map((envio) =>
                  order.is_pilot_test ? (
                    <EnvioDePrueba key={envio.id} shipment={envio} />
                  ) : (
                    <EnvioDelComprador key={envio.id} shipment={envio} />
                  ),
                )}
              </ul>
            </Card>
          </section>
        )}

        <section aria-labelledby="order-items-title">
          <h2 id="order-items-title" className="font-display text-[16px] font-bold text-text-primary mb-3">
            Obras en esta orden
          </h2>
          <Card className="divide-y divide-border">
            {order.items.map((item) => {
              const title = item.artwork_title || 'Obra'
              return (
                <div key={item.id} className="flex items-center gap-4 p-4">
                  {item.artwork_image_url ? (
                    <img
                      src={item.artwork_image_url}
                      alt={title}
                      className="h-16 w-16 flex-none rounded-md object-cover"
                    />
                  ) : (
                    <div className="h-16 w-16 flex-none rounded-md bg-bg-subtle flex items-center justify-center text-text-muted">
                      <ImageOff size={20} aria-hidden />
                    </div>
                  )}
                  <div className="min-w-0 flex-1">
                    {/* Si la obra se eliminó, la orden conserva el título pero no hay a dónde enlazar */}
                    {item.artwork ? (
                      <Link
                        to={ROUTES.ARTWORK_DETAIL(item.artwork)}
                        className="font-body text-sm font-semibold text-text-primary hover:underline line-clamp-1"
                      >
                        {title}
                      </Link>
                    ) : (
                      <p className="font-body text-sm font-semibold text-text-primary line-clamp-1">{title}</p>
                    )}
                    {item.artist_name &&
                      (item.artist_slug ? (
                        <Link
                          to={ROUTES.ARTIST_DETAIL(item.artist_slug)}
                          className="font-body text-[12px] text-text-muted hover:underline"
                        >
                          {item.artist_name}
                        </Link>
                      ) : (
                        <p className="font-body text-[12px] text-text-muted">{item.artist_name}</p>
                      ))}
                  </div>
                  <p className="font-body font-semibold text-text-primary text-sm flex-none">
                    {formatCurrency(item.price)}
                  </p>
                </div>
              )
            })}
            <div className="flex items-center justify-between p-4">
              <p className="font-body text-sm font-semibold text-text-primary">Total</p>
              <p className="font-display font-extrabold text-naranja text-[18px]">
                {formatCurrency(order.total_amount)}
              </p>
            </div>
          </Card>
        </section>
      </div>
    </div>
  )
}
