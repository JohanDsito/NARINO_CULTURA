import { useState } from 'react'
import { Link } from 'react-router-dom'
import { useQuery } from '@tanstack/react-query'
import { ShoppingBag } from 'lucide-react'
import { format } from 'date-fns'
import { es } from 'date-fns/locale'
import { getOrders } from '@/api/marketplace.api'
import { Card } from '@/components/ui/card'
import { PageShell } from '@/components/layout/page-shell'
import { OrderBadges } from '@/components/orders/order-badges'
import { OrderPaymentSection } from '@/components/orders/order-payment-section'
import { ROUTES } from '@/constants/routes'
import { useStartPayment } from '@/hooks/useStartPayment'
import { formatCurrency } from '@/utils'

export default function OrdersPage() {
  const { data: orders = [], isLoading } = useQuery({
    queryKey: ['orders'],
    queryFn: () => getOrders(),
    staleTime: 2 * 60 * 1000,
  })
  const startPayment = useStartPayment()
  // Hora de referencia para los plazos, tomada al abrir la página (el render debe ser puro)
  const [now] = useState(() => Date.now())

  return (
    <div className="min-h-screen pt-16">
      <PageShell eyebrow="Tienda" accent="naranja" title="Mis pedidos" subtitle="Historial de órdenes y estados de compra" />

      <main className="mx-auto max-w-4xl px-6 py-8">
        {isLoading ? (
          <div className="space-y-4">
            {Array.from({ length: 3 }).map((_, i) => (
              <div key={i} className="rounded-card border border-border bg-bg-card animate-pulse h-28" />
            ))}
          </div>
        ) : orders.length === 0 ? (
          <div className="flex flex-col items-center gap-3 py-24 text-text-muted">
            <ShoppingBag size={40} className="opacity-30" />
            <p className="font-body text-sm">Aún no has realizado ningún pedido.</p>
          </div>
        ) : (
          <div className="space-y-4">
            {orders.map((order) => (
                <Card key={order.id} className="p-5">
                  <div className="flex flex-wrap items-start justify-between gap-4">
                    <div>
                      <p className="font-body text-[11px] uppercase tracking-widest text-text-muted mb-1">
                        Orden
                      </p>
                      <p className="font-mono text-text-primary text-sm font-semibold">
                        #{order.id.slice(0, 8).toUpperCase()}
                      </p>
                      <p className="font-body text-text-muted text-[12px] mt-0.5">
                        {format(new Date(order.created_at), "d 'de' MMMM yyyy", { locale: es })}
                      </p>
                      <Link
                        to={ROUTES.ORDER_DETAIL(order.id)}
                        className="mt-1 inline-block font-body text-[13px] font-semibold text-naranja hover:underline"
                      >
                        Ver detalle
                      </Link>
                    </div>

                    <div className="text-right">
                      <p className="font-display font-extrabold text-naranja text-[20px]">
                        {formatCurrency(order.total_amount)}
                      </p>
                      <OrderBadges order={order} className="mt-1 justify-end" />
                    </div>
                  </div>

                  <OrderPaymentSection order={order} now={now} startPayment={startPayment} />

                  {order.items.length > 0 && (
                    <div className="mt-4 pt-4 border-t border-border">
                      <p className="font-body text-[11px] uppercase tracking-widest text-text-muted mb-2">
                        {order.items.length} {order.items.length === 1 ? 'obra' : 'obras'}
                      </p>
                      <div className="space-y-1">
                        {order.items.map((item) => (
                          <div key={item.id} className="flex justify-between items-center">
                            <p className="font-body text-text-primary text-sm line-clamp-1">
                              {item.artwork_title ?? 'Obra'}
                            </p>
                            <p className="font-body font-semibold text-text-primary text-sm flex-none ml-4">
                              {formatCurrency(item.price)}
                            </p>
                          </div>
                        ))}
                      </div>
                    </div>
                  )}
                </Card>
            ))}
          </div>
        )}
      </main>
    </div>
  )
}
