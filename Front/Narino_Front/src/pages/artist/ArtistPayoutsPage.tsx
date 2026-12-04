import { Link } from 'react-router-dom'
import { useQuery } from '@tanstack/react-query'
import { format } from 'date-fns'
import { es } from 'date-fns/locale'
import { Wallet } from 'lucide-react'

import { getMyPayouts, type Payout } from '@/api/payouts.api'
import { PageShell } from '@/components/layout/page-shell'
import { Button } from '@/components/ui/button'
import { Card, CardContent } from '@/components/ui/card'
import { Skeleton } from '@/components/ui/skeleton'
import { PAYOUT_STATUS } from '@/constants/labels'
import { ROUTES } from '@/constants/routes'
import { formatCurrency } from '@/utils'

const fecha = (iso: string) => format(new Date(`${iso.slice(0, 10)}T12:00:00`), "d 'de' MMMM 'de' yyyy", { locale: es })

function Liquidacion({ payout }: { payout: Payout }) {
  // Un estado que esta versión no conoce se muestra con la etiqueta del backend, sin romper la página
  const estado = PAYOUT_STATUS[payout.status] ?? { label: payout.status_display, color: 'bg-bg-subtle text-text-muted' }
  const conComision = Number(payout.commission_amount) > 0
  const conEnvio = Number(payout.shipping_amount) > 0
  return (
    <li className="flex flex-col gap-2 rounded-card border border-border bg-bg-card p-4 sm:flex-row sm:items-center sm:justify-between">
      <div className="min-w-0">
        <p className="font-medium text-text-primary">{payout.artworks.join(', ')}</p>
        <p className="text-sm text-text-secondary">
          Orden #{payout.order_reference} · vendida el {fecha(payout.created_at)}
          {conComision &&
            ` · ${formatCurrency(Number(payout.gross_amount))} menos ${payout.commission_percent} % de comisión`}
          {conEnvio && ` · incluye ${formatCurrency(Number(payout.shipping_amount))} del envío`}
        </p>
        {payout.hold_reason && <p className="text-sm text-text-secondary">{payout.hold_reason}</p>}
        {payout.status === 'PAGADA' && (
          <p className="text-sm text-text-secondary">
            Te pagamos el {fecha(payout.paid_at!)} · referencia {payout.transfer_reference}
          </p>
        )}
      </div>
      <div className="flex items-center gap-3 sm:flex-col sm:items-end">
        <span className="font-semibold text-text-primary">{formatCurrency(Number(payout.net_amount))}</span>
        <span className={`rounded-tag px-2.5 py-0.5 text-[11px] font-medium ${estado.color}`}>{estado.label}</span>
      </div>
    </li>
  )
}

/** «Mis pagos» (#480): lo que la plataforma le debe al artista por sus ventas y lo que ya le transfirió. */
export default function ArtistPayoutsPage() {
  const { data, isLoading } = useQuery({ queryKey: ['my-payouts'], queryFn: getMyPayouts })

  return (
    <div className="min-h-screen pt-16">
      <PageShell title="Mis pagos" subtitle="Lo que te corresponde de tus ventas y cuándo te lo transferimos" />
      <div className="mx-auto flex max-w-4xl flex-col gap-6 px-6 py-8">
        {isLoading || !data ? (
          <Skeleton className="h-40 w-full" />
        ) : (
          <>
            <section className="grid gap-4 sm:grid-cols-3" aria-label="Totales">
              <Card>
                <CardContent className="p-5">
                  <p className="text-xs font-medium uppercase tracking-wide text-text-secondary">Retenido hasta la entrega</p>
                  <p className="text-2xl font-semibold text-text-primary">{formatCurrency(Number(data.held_total))}</p>
                </CardContent>
              </Card>
              <Card>
                <CardContent className="p-5">
                  <p className="text-xs font-medium uppercase tracking-wide text-text-secondary">Por pagarte</p>
                  <p className="text-2xl font-semibold text-text-primary">{formatCurrency(Number(data.pending_total))}</p>
                </CardContent>
              </Card>
              <Card>
                <CardContent className="p-5">
                  <p className="text-xs font-medium uppercase tracking-wide text-text-secondary">Ya te pagamos</p>
                  <p className="text-2xl font-semibold text-text-primary">{formatCurrency(Number(data.paid_total))}</p>
                </CardContent>
              </Card>
            </section>

            <section className="flex flex-col gap-2 rounded-card border border-border p-4 sm:flex-row sm:items-center sm:justify-between">
              {data.payout_account ? (
                <p className="text-sm text-text-secondary">
                  Te transferimos a {data.payout_account.method === 'NEQUI' ? 'Nequi' : data.payout_account.bank_name}{' '}
                  {data.payout_account.account}, a nombre de {data.payout_account.holder_name}.
                </p>
              ) : (
                <p className="text-sm text-text-secondary">
                  Todavía no registras tus datos de pago: sin ellos no podemos transferirte.
                </p>
              )}
              <Button asChild variant="outline" size="sm">
                <Link to={ROUTES.DASHBOARD.PROFILE}>{data.payout_account ? 'Cambiar datos de pago' : 'Registrar datos de pago'}</Link>
              </Button>
            </section>

            {data.results.length === 0 ? (
              <div className="flex flex-col items-center gap-3 py-16 text-text-muted">
                <Wallet size={40} className="opacity-30" aria-hidden />
                <p className="text-sm">Cuando vendas una obra, aquí verás lo que te corresponde.</p>
              </div>
            ) : (
              <ul className="flex flex-col gap-3" aria-label="Liquidaciones">
                {data.results.map((payout) => (
                  <Liquidacion key={payout.id} payout={payout} />
                ))}
              </ul>
            )}
          </>
        )}
      </div>
    </div>
  )
}
