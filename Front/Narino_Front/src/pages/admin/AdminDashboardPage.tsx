import type { ReactNode } from 'react'
import { Link } from 'react-router-dom'
import { useQuery } from '@tanstack/react-query'
import { format } from 'date-fns'
import { es } from 'date-fns/locale'
import {
  ArrowRight,
  CalendarClock,
  CheckCircle2,
  Gavel,
  Image,
  Receipt,
  RefreshCw,
  ShoppingBag,
  TrendingUp,
  UserPlus,
  Users,
  type LucideIcon,
} from 'lucide-react'

import { getAdminMetrics, getAdminTransactions } from '@/api/admin.api'
import { AdminPageHeader } from '@/components/admin/admin-page-header'
import { eventosPendientes, obrasPendientes, subastasPendientes } from '@/components/admin/pendientes'
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card'
import { Button } from '@/components/ui/button'
import { TRANSACTION_STATUS_LABELS, eventType } from '@/constants/labels'
import { formatCurrency } from '@/utils'

const REFETCH_INTERVAL = 30_000
const fecha = (iso: string) => format(new Date(iso), 'd MMM yyyy', { locale: es })

function StatCard({
  icon: Icon,
  label,
  value,
  color,
  href,
}: {
  icon: LucideIcon
  label: string
  value: number | string
  color: string
  href: string
}) {
  return (
    <Link to={href} className="group block h-full rounded-card focus-visible:outline-2">
      <Card className="h-full p-0 transition-shadow group-hover:shadow-md md:p-0">
        <CardContent className="flex h-full flex-col gap-3 p-4">
          <div className="flex items-center justify-between">
            <div className={`flex h-9 w-9 flex-none items-center justify-center rounded-xl ${color}`}>
              <Icon size={18} aria-hidden />
            </div>
            <ArrowRight
              size={15}
              aria-hidden
              className="text-text-secondary transition-transform group-hover:translate-x-0.5"
            />
          </div>
          <div>
            <p className="text-[11px] font-medium uppercase tracking-wide text-text-secondary">{label}</p>
            <p className="mt-1 text-xl font-bold leading-none text-text-primary md:text-2xl">{value}</p>
          </div>
        </CardContent>
      </Card>
    </Link>
  )
}

/** Una cola de moderación: cuántos esperan, los tres primeros y el enlace a la sección donde se revisan. */
function Cola({
  icon: Icon,
  titulo,
  href,
  items,
  vacio,
}: {
  icon: LucideIcon
  titulo: string
  href: string
  items: { id: string; titulo: string; detalle: ReactNode }[]
  vacio: string
}) {
  return (
    <Card className="flex flex-col p-0 md:p-0">
      <CardHeader className="flex flex-row items-center justify-between gap-2 pb-3">
        <CardTitle nivel={3} className="flex items-center gap-2 text-sm">
          <Icon size={16} className="text-oro" aria-hidden />
          {titulo}
          <span
            className={`flex h-5 min-w-5 items-center justify-center rounded-full px-1.5 text-[11px] font-bold ${
              items.length > 0 ? 'bg-oro-fill text-on-oro' : 'bg-bg-subtle text-text-secondary'
            }`}
          >
            {items.length}
          </span>
        </CardTitle>
        <Link to={href} className="flex items-center gap-1 text-xs font-semibold text-azul hover:underline">
          Revisar <ArrowRight size={11} aria-hidden />
        </Link>
      </CardHeader>
      <CardContent className="flex-1">
        {items.length === 0 ? (
          <p className="flex items-center gap-1.5 text-xs text-text-secondary">
            <CheckCircle2 size={14} className="text-verde" aria-hidden />
            {vacio}
          </p>
        ) : (
          <ul className="space-y-2">
            {items.slice(0, 3).map((item) => (
              <li key={item.id} className="rounded-lg border border-border px-3 py-2">
                <p className="truncate text-sm font-medium text-text-primary">{item.titulo}</p>
                <p className="truncate text-[11px] text-text-secondary">{item.detalle}</p>
              </li>
            ))}
            {items.length > 3 && (
              <li>
                <Link to={href} className="block pt-1 text-center text-xs font-semibold text-azul hover:underline">
                  Ver {items.length - 3} más →
                </Link>
              </li>
            )}
          </ul>
        )}
      </CardContent>
    </Card>
  )
}

export default function AdminDashboardPage() {
  const metricsQuery = useQuery({
    queryKey: ['admin-metrics'],
    queryFn: () => getAdminMetrics(),
    staleTime: 0,
    refetchInterval: REFETCH_INTERVAL,
  })
  const obrasQuery = useQuery(obrasPendientes)
  const eventosQuery = useQuery(eventosPendientes)
  const subastasQuery = useQuery(subastasPendientes)
  const transactionsQuery = useQuery({
    queryKey: ['admin-transactions'],
    queryFn: () => getAdminTransactions(),
    staleTime: 0,
    refetchInterval: REFETCH_INTERVAL,
  })

  const m = metricsQuery.data
  const obras = obrasQuery.data ?? []
  const eventos = eventosQuery.data ?? []
  const subastas = subastasQuery.data ?? []
  const transactions = (transactionsQuery.data ?? []).slice(0, 6)
  const queries = [metricsQuery, obrasQuery, eventosQuery, subastasQuery, transactionsQuery]
  const isRefetching = queries.some((q) => q.isFetching)
  const revenue = Number(m?.revenue_last_30_days)

  return (
    <>
      <AdminPageHeader
        title="Panel de administración"
        subtitle="Lo que pasa en la plataforma y lo que espera tu revisión. Se actualiza cada 30 segundos."
        actions={
          <Button
            variant="outline"
            size="sm"
            className="gap-2"
            onClick={() => queries.forEach((q) => void q.refetch())}
            disabled={isRefetching}
          >
            <RefreshCw size={14} className={isRefetching ? 'animate-spin' : ''} aria-hidden />
            Actualizar
          </Button>
        }
      />

      <div className="flex flex-col gap-8">
        <section aria-label="Cifras" className="grid grid-cols-2 gap-3 sm:gap-4 lg:grid-cols-5">
          <StatCard
            icon={Users}
            label="Usuarios totales"
            value={m?.total_users ?? '—'}
            href="/admin/users"
            color="bg-azul-tint text-azul"
          />
          <StatCard
            icon={UserPlus}
            label="Nuevos usuarios (30d)"
            value={m?.new_users_last_30_days ?? '—'}
            href="/admin/users"
            color="bg-oro-tint text-oro"
          />
          <StatCard
            icon={Image}
            label="Obras publicadas"
            value={m?.total_artworks ?? '—'}
            href="/admin/artworks"
            color="bg-magenta-tint text-magenta"
          />
          <StatCard
            icon={ShoppingBag}
            label="Transacciones"
            value={m?.total_transactions ?? '—'}
            href="/admin/transactions"
            color="bg-naranja-tint text-naranja"
          />
          <div className="col-span-2 lg:col-span-1">
            <StatCard
              icon={TrendingUp}
              label="Ingresos (30d)"
              value={m?.revenue_last_30_days != null && !isNaN(revenue) ? formatCurrency(revenue) : '—'}
              href="/admin/transactions"
              color="bg-verde-tint text-verde"
            />
          </div>
        </section>

        <section aria-labelledby="por-revisar">
          <h2 id="por-revisar" className="mb-3 text-lg font-bold text-text-primary">
            Por revisar
          </h2>
          <div className="grid gap-4 md:grid-cols-3">
            <Cola
              icon={Image}
              titulo="Obras"
              href="/admin/artworks"
              vacio="No hay obras pendientes"
              items={obras.map((a) => ({
                id: a.id,
                titulo: a.title,
                detalle: `${a.artist_slug} · ${formatCurrency(parseFloat(a.price))}`,
              }))}
            />
            <Cola
              icon={CalendarClock}
              titulo="Eventos"
              href="/admin/events"
              vacio="No hay eventos pendientes"
              items={eventos.map((ev) => ({
                id: ev.id,
                titulo: ev.title,
                detalle: `${eventType(ev.event_type).label} · ${ev.location} · ${fecha(ev.start_date)}`,
              }))}
            />
            <Cola
              icon={Gavel}
              titulo="Subastas"
              href="/admin/auctions"
              vacio="No hay subastas pendientes"
              items={subastas.map((s) => ({
                id: s.id,
                titulo: s.artwork_title ?? 'Obra sin título',
                detalle: `${s.artist_name ?? '—'} · base ${formatCurrency(s.base_price)}`,
              }))}
            />
          </div>
        </section>

        <section>
          <Card className="p-0 md:p-0">
            <CardHeader className="flex flex-row items-center justify-between pb-3">
              <CardTitle nivel={2} className="flex items-center gap-2 text-base">
                <Receipt size={18} aria-hidden />
                Transacciones recientes
              </CardTitle>
              <Link
                to="/admin/transactions"
                className="flex items-center gap-1 text-xs font-semibold text-azul hover:underline"
              >
                Ver todas <ArrowRight size={11} aria-hidden />
              </Link>
            </CardHeader>
            <CardContent>
              {transactions.length === 0 ? (
                <p className="py-6 text-center text-sm text-text-secondary">No hay transacciones registradas.</p>
              ) : (
                <ul className="divide-y divide-border">
                  {transactions.map((order) => {
                    const statusInfo = TRANSACTION_STATUS_LABELS[order.status] ?? { label: order.status, color: '' }
                    return (
                      <li key={order.id} className="flex items-center justify-between gap-4 py-2.5">
                        <div className="min-w-0">
                          <p className="font-mono text-xs text-text-primary">
                            #{order.order_id.slice(0, 8).toUpperCase()}
                          </p>
                          <p className="text-[11px] text-text-secondary">
                            {order.order_type === 'COMPRA_DIRECTA' ? 'Directa' : 'Subasta'} ·{' '}
                            {order.created_at ? fecha(order.created_at) : '—'}
                          </p>
                        </div>
                        <div className="flex flex-none items-center gap-3">
                          <span className="text-sm font-semibold text-text-primary">
                            {order.total_amount ? formatCurrency(parseFloat(order.total_amount)) : '—'}
                          </span>
                          <span className={`rounded-full px-2 py-0.5 text-[10px] font-medium ${statusInfo.color}`}>
                            {statusInfo.label}
                          </span>
                        </div>
                      </li>
                    )
                  })}
                </ul>
              )}
            </CardContent>
          </Card>
        </section>
      </div>
    </>
  )
}
