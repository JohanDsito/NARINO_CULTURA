import { useState, type FormEvent } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { Banknote } from 'lucide-react'
import { toast } from 'sonner'

import {
  getAdminPayouts,
  markPayoutPaid,
  type AdminPayout,
  type PayoutAccount,
  type PayoutStatus,
} from '@/api/payouts.api'
import { FormField } from '@/components/forms'
import { AdminPageHeader } from '@/components/admin/admin-page-header'
import { FiltroSegmentado, type OpcionFiltro } from '@/components/admin/filtro-segmentado'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Skeleton } from '@/components/ui/skeleton'
import { PAYOUT_STATUS } from '@/constants/labels'
import { formatCurrency } from '@/utils'
import { getApiErrorMessage } from '@/utils/apiError'
import { hoyEnColombia } from '@/utils/datetime'

const FILTROS: OpcionFiltro<PayoutStatus | ''>[] = [
  { valor: 'RETENIDA', etiqueta: PAYOUT_STATUS.RETENIDA.plural },
  { valor: 'PENDIENTE', etiqueta: PAYOUT_STATUS.PENDIENTE.plural },
  { valor: 'PAGADA', etiqueta: PAYOUT_STATUS.PAGADA.plural },
  { valor: 'ANULADA', etiqueta: PAYOUT_STATUS.ANULADA.plural },
  { valor: '', etiqueta: 'Todas' },
]

const DOCUMENTOS: Record<PayoutAccount['document_type'], string> = { CC: 'C.C.', CE: 'C.E.', NIT: 'NIT', PASAPORTE: 'Pasaporte' }

/** Adónde transferir, completo: el administrador lo necesita para hacer el pago. */
function DatosDePago({ cuenta }: { cuenta: PayoutAccount | null }) {
  if (!cuenta) return <p className="text-sm text-error">Sin datos de pago: pídeselos al artista antes de pagarle.</p>
  const destino =
    cuenta.method === 'NEQUI'
      ? `Nequi ${cuenta.nequi_phone}`
      : `${cuenta.bank_name} · ${cuenta.account_type === 'AHORROS' ? 'Ahorros' : 'Corriente'} ${cuenta.account_number}`
  return (
    <p className="text-sm text-text-secondary">
      {cuenta.holder_name} · {DOCUMENTOS[cuenta.document_type]} {cuenta.document_number} · {destino}
    </p>
  )
}

function MarcarPagada({ payout, alTerminar }: { payout: AdminPayout; alTerminar: () => void }) {
  const queryClient = useQueryClient()
  // El backend no acepta una fecha posterior a hoy en Colombia: la propuesta y el máximo salen de ese mismo «hoy»
  const [fecha, setFecha] = useState(hoyEnColombia)
  const [referencia, setReferencia] = useState('')
  const [error, setError] = useState<string>()
  const marcar = useMutation({
    mutationFn: () => markPayoutPaid(payout.id, { paid_at: fecha, transfer_reference: referencia.trim() }),
    onSuccess: async () => {
      await queryClient.invalidateQueries({ queryKey: ['admin-payouts'] })
      toast.success(`Registramos el pago a ${payout.artist.name}.`)
      alTerminar()
    },
    onError: (err) => toast.error(getApiErrorMessage(err)),
  })

  const enviar = (e: FormEvent) => {
    e.preventDefault()
    if (!referencia.trim()) {
      setError('Escribe la referencia de la transferencia.')
      return
    }
    marcar.mutate()
  }

  return (
    <form onSubmit={enviar} noValidate aria-label={`Registrar el pago a ${payout.artist.name}`} className="grid gap-3 sm:grid-cols-[auto_1fr_auto] sm:items-end">
      <FormField id={`fecha-${payout.id}`} label="Fecha de pago">
        <Input id={`fecha-${payout.id}`} type="date" value={fecha} max={hoyEnColombia()} onChange={(e) => setFecha(e.target.value)} />
      </FormField>
      <FormField id={`referencia-${payout.id}`} label="Referencia de la transferencia" error={error}>
        <Input id={`referencia-${payout.id}`} value={referencia} maxLength={120} onChange={(e) => setReferencia(e.target.value)} />
      </FormField>
      <div className="flex gap-2">
        <Button type="submit" disabled={marcar.isPending}>
          {marcar.isPending ? 'Guardando…' : 'Guardar'}
        </Button>
        <Button type="button" variant="outline" onClick={alTerminar}>
          Cancelar
        </Button>
      </div>
    </form>
  )
}

function Fila({ payout }: { payout: AdminPayout }) {
  const [marcando, setMarcando] = useState(false)
  const estado = PAYOUT_STATUS[payout.status] ?? { label: payout.status_display, color: 'bg-bg-subtle text-text-muted' }
  const conEnvio = Number(payout.shipping_amount) > 0
  return (
    <li className="flex flex-col gap-3 rounded-card border border-border bg-bg-card p-4">
      <div className="flex flex-col gap-2 sm:flex-row sm:items-start sm:justify-between">
        <div className="min-w-0">
          <p className="font-medium text-text-primary">
            {payout.artist.name} <span className="text-sm font-normal text-text-secondary">{payout.artist.email}</span>
          </p>
          <p className="text-sm text-text-secondary">
            Orden #{payout.order_reference} · {payout.artworks.join(', ')}
            {conEnvio && ` · incluye ${formatCurrency(Number(payout.shipping_amount))} del envío`}
          </p>
          {payout.hold_reason && <p className="text-sm text-text-secondary">{payout.hold_reason}</p>}
          <DatosDePago cuenta={payout.payout_account} />
          {payout.status === 'PAGADA' && (
            <p className="text-sm text-text-secondary">
              Pagada el {payout.paid_at} · referencia {payout.transfer_reference}
            </p>
          )}
        </div>
        <div className="flex items-center gap-3 sm:flex-col sm:items-end">
          <span className="font-semibold text-text-primary">{formatCurrency(Number(payout.net_amount))}</span>
          <span className={`rounded-tag px-2.5 py-0.5 text-[11px] font-medium ${estado.color}`}>{estado.label}</span>
          {payout.status === 'PENDIENTE' && !marcando && (
            <Button size="sm" onClick={() => setMarcando(true)}>
              Marcar pagada
            </Button>
          )}
        </div>
      </div>
      {marcando && <MarcarPagada payout={payout} alTerminar={() => setMarcando(false)} />}
    </li>
  )
}

/** «Pagos a artistas» (#480): lo que se le debe a cada artista, a dónde transferirle y el registro de cada pago. */
export default function AdminPayoutsPage() {
  const [filtro, setFiltro] = useState<PayoutStatus | ''>('PENDIENTE')
  const { data, isLoading } = useQuery({
    queryKey: ['admin-payouts', filtro],
    queryFn: () => getAdminPayouts(filtro || undefined),
  })

  return (
    <>
      <AdminPageHeader title="Pagos a artistas" subtitle="Lo que se le debe a cada artista por sus ventas y el registro de cada transferencia" />
      <div className="flex flex-col gap-5">
        <FiltroSegmentado etiqueta="Estado" opciones={FILTROS} valor={filtro} onChange={setFiltro} />
        {isLoading || !data ? (
          <Skeleton className="h-40 w-full" />
        ) : (
          <>
            <p className="text-sm text-text-secondary">
              Retenido hasta la entrega:{' '}
              <strong className="text-text-primary">{formatCurrency(Number(data.held_total))}</strong> · Por pagar:{' '}
              <strong className="text-text-primary">{formatCurrency(Number(data.pending_total))}</strong> · Pagado:{' '}
              <strong className="text-text-primary">{formatCurrency(Number(data.paid_total))}</strong>
            </p>
            {data.results.length === 0 ? (
              <div className="flex flex-col items-center gap-3 py-16 text-text-muted">
                <Banknote size={40} className="opacity-30" aria-hidden />
                <p className="text-sm">No hay liquidaciones en esta lista.</p>
              </div>
            ) : (
              <ul className="flex flex-col gap-3" aria-label="Liquidaciones">
                {data.results.map((payout) => (
                  <Fila key={payout.id} payout={payout} />
                ))}
              </ul>
            )}
          </>
        )}
      </div>
    </>
  )
}
