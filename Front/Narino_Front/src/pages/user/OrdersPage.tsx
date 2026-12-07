import { useState } from 'react'
import { Link } from 'react-router-dom'
import { keepPreviousData, useQuery } from '@tanstack/react-query'
import { ShoppingBag } from 'lucide-react'
import { format } from 'date-fns'
import { es } from 'date-fns/locale'
import { getOrders, type OrderFilters } from '@/api/marketplace.api'
import { Button } from '@/components/ui/button'
import { Card } from '@/components/ui/card'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { Select } from '@/components/ui/select'
import { ORDER_STATUS_LABELS } from '@/constants/labels'
import { PageShell } from '@/components/layout/page-shell'
import { OrderBadges } from '@/components/orders/order-badges'
import { OrderPaymentSection } from '@/components/orders/order-payment-section'
import { ROUTES } from '@/constants/routes'
import { useStartPayment } from '@/hooks/useStartPayment'
import { formatCurrency } from '@/utils'

const SIN_FILTROS: OrderFilters = { status: '', date_from: '', date_to: '' }

export default function OrdersPage() {
  // HU-24: filtros por estado y por fechas; los aplica el backend
  const [filtros, setFiltros] = useState<OrderFilters>(SIN_FILTROS)
  const fechasAlReves = Boolean(filtros.date_from && filtros.date_to && filtros.date_to < filtros.date_from)
  const conFiltros = Boolean(filtros.status || filtros.date_from || filtros.date_to)
  const { data: orders = [], isLoading } = useQuery({
    queryKey: ['orders', filtros],
    queryFn: () => getOrders(filtros),
    staleTime: 2 * 60 * 1000,
    // Al cambiar un filtro se queda la lista anterior hasta que llega la nueva
    placeholderData: keepPreviousData,
    enabled: !fechasAlReves,
  })
  const cambiar = (campo: keyof OrderFilters) => (valor: string) => setFiltros((f) => ({ ...f, [campo]: valor }))
  const startPayment = useStartPayment()
  // Hora de referencia para los plazos, tomada al abrir la página (el render debe ser puro)
  const [now] = useState(() => Date.now())

  return (
    <div className="min-h-screen pt-16">
      <PageShell eyebrow="Tienda" accent="naranja" title="Mis pedidos" subtitle="Historial de órdenes y estados de compra" />

      <div className="mx-auto max-w-4xl px-6 py-8">
        {(conFiltros || orders.length > 0) && (
          <div className="mb-6 flex flex-wrap items-end gap-4">
            <div className="space-y-1.5">
              <Label htmlFor="pedidos-estado">Estado</Label>
              <Select id="pedidos-estado" value={filtros.status} onChange={(e) => cambiar('status')(e.target.value)}>
                <option value="">Todos</option>
                {Object.entries(ORDER_STATUS_LABELS).map(([valor, { plural }]) => (
                  <option key={valor} value={valor}>
                    {plural}
                  </option>
                ))}
              </Select>
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="pedidos-desde">Desde</Label>
              <Input id="pedidos-desde" type="date" value={filtros.date_from} onChange={(e) => cambiar('date_from')(e.target.value)} />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="pedidos-hasta">Hasta</Label>
              <Input
                id="pedidos-hasta"
                type="date"
                value={filtros.date_to}
                min={filtros.date_from || undefined}
                aria-invalid={fechasAlReves}
                aria-describedby={fechasAlReves ? 'pedidos-fechas-error' : undefined}
                onChange={(e) => cambiar('date_to')(e.target.value)}
              />
            </div>
            {conFiltros && (
              <Button variant="ghost" size="sm" onClick={() => setFiltros(SIN_FILTROS)}>
                Quitar filtros
              </Button>
            )}
            {fechasAlReves && (
              <p id="pedidos-fechas-error" role="alert" className="w-full font-body text-[13px] text-error">
                La fecha final no puede ser anterior a la inicial.
              </p>
            )}
          </div>
        )}

        {isLoading ? (
          <div className="space-y-4">
            {Array.from({ length: 3 }).map((_, i) => (
              <div key={i} className="rounded-card border border-border bg-bg-card animate-pulse h-28" />
            ))}
          </div>
        ) : orders.length === 0 ? (
          <div className="flex flex-col items-center gap-3 py-24 text-text-muted">
            <ShoppingBag size={40} className="opacity-30" />
            <p className="font-body text-sm">
              {conFiltros ? 'Ningún pedido coincide con los filtros.' : 'Aún no has realizado ningún pedido.'}
            </p>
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
      </div>
    </div>
  )
}
