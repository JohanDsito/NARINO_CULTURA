import { useState, type FormEvent } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { format } from 'date-fns'
import { es } from 'date-fns/locale'
import { Receipt } from 'lucide-react'
import { toast } from 'sonner'

import {
  getAdminTransactions,
  registerTransactionRefund,
  type AdminTransaction,
  type AdminTransactionFilter,
} from '@/api/admin.api'
import { AdminPageHeader } from '@/components/admin/admin-page-header'
import { FiltroSegmentado, type OpcionFiltro } from '@/components/admin/filtro-segmentado'
import { TableHeaderCells } from '@/components/data'
import { FormField } from '@/components/forms'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { REFUND_REASON_LABELS, TRANSACTION_STATUS_LABELS } from '@/constants/labels'
import { LARGO } from '@/constants/limites'
import { useUnSoloEnvio } from '@/hooks/useUnSoloEnvio'
import { formatCurrency } from '@/utils'
import { getApiErrorMessage } from '@/utils/apiError'

const FILTROS: OpcionFiltro<AdminTransactionFilter>[] = [
  { valor: '', etiqueta: 'Todas' },
  { valor: 'POR_DEVOLVER', etiqueta: 'Por devolver' },
  { valor: 'APROBADO', etiqueta: 'Aprobadas' },
  { valor: 'PENDIENTE', etiqueta: 'Pendientes' },
  { valor: 'RECHAZADO', etiqueta: 'Rechazadas' },
  { valor: 'REEMBOLSADO', etiqueta: 'Reembolsadas' },
]

const POR_DEVOLVER = new Set(['MONTO_DISTINTO', 'POR_REEMBOLSAR'])

function referencia(tx: AdminTransaction) {
  return `#${tx.order_id.slice(0, 8).toUpperCase()}`
}

function fecha(valor: string | null) {
  return valor ? format(new Date(valor), 'd MMM yyyy', { locale: es }) : '—'
}

/** Un cobro que Wompi aprobó pero que no pagó el pedido: por qué se devuelve y el registro del reembolso. */
function CobroPorDevolver({ tx }: { tx: AdminTransaction }) {
  const queryClient = useQueryClient()
  const [valor, setValor] = useState('')
  const [error, setError] = useState<string>()
  const registrar = useMutation({
    mutationFn: () => registerTransactionRefund(tx.id, valor.trim()),
    onSuccess: async () => {
      await queryClient.invalidateQueries({ queryKey: ['admin-transactions'] })
      toast.success('Registramos el reembolso y le avisamos al comprador.')
    },
    onError: (e: unknown) => toast.error(getApiErrorMessage(e)),
  })
  const registrarUnaVez = useUnSoloEnvio(() => registrar.mutateAsync())

  const enviar = (e: FormEvent) => {
    e.preventDefault()
    if (!valor.trim()) {
      setError('Escribe la referencia del reembolso.')
      return
    }
    setError(undefined)
    void registrarUnaVez(undefined)
  }

  const id = `devolver-${tx.id}`
  return (
    <li className="space-y-3 rounded-card border border-border bg-bg-card p-4">
      <div className="flex flex-wrap items-baseline justify-between gap-2">
        <p className="font-body text-sm font-medium text-text-primary">
          Devolver {formatCurrency(parseFloat(tx.amount))} a {tx.buyer_email}
        </p>
        <span className="font-mono text-xs text-text-muted">{referencia(tx)}</span>
      </div>
      <p className="font-body text-[13px] text-text-secondary">
        {REFUND_REASON_LABELS[tx.refund_reason] ?? 'Cobro que no pagó el pedido'}. Pedido por{' '}
        {formatCurrency(parseFloat(tx.total_amount))} · transacción de Wompi {tx.wompi_transaction_id || 'sin id'} ·{' '}
        {fecha(tx.created_at)}
      </p>
      <form onSubmit={enviar} noValidate aria-label="Registrar el reembolso" className="grid gap-3 sm:grid-cols-[1fr_auto] sm:items-end">
        <FormField id={`${id}-referencia`} label="Referencia del reembolso" error={error}>
          <Input id={`${id}-referencia`} value={valor} maxLength={LARGO.referenciaReembolso} onChange={(e) => setValor(e.target.value)} />
        </FormField>
        <Button type="submit" size="sm" disabled={registrar.isPending}>
          {registrar.isPending ? 'Guardando…' : 'Registrar el reembolso'}
        </Button>
      </form>
    </li>
  )
}

function Tabla({ transacciones, onDevolver }: { transacciones: AdminTransaction[]; onDevolver: () => void }) {
  return (
    <div className="overflow-hidden rounded-card border border-border">
      {/* En el celular cada fila es una tarjeta de dos columnas; desde md vuelve a ser la tabla */}
      <table className="block w-full text-left md:table">
        <thead className="hidden border-b border-border bg-bg-card md:table-header-group">
          <tr>
            <TableHeaderCells columns={['Orden', 'Comprador', 'Tipo', 'Monto', 'Pago', 'Fecha']} />
          </tr>
        </thead>
        <tbody className="block divide-y divide-border md:table-row-group">
          {transacciones.map((tx) => {
            const statusInfo = TRANSACTION_STATUS_LABELS[tx.status] ?? { label: tx.status, color: '' }
            return (
              <tr key={tx.id} className="grid grid-cols-2 items-center gap-x-3 gap-y-1 px-4 py-3 transition-colors hover:bg-bg-card/50 md:table-row md:p-0">
                <td className="md:table-cell md:px-4 md:py-3 min-w-0 font-mono text-text-primary text-sm">{referencia(tx)}</td>
                <td className="md:table-cell md:px-4 md:py-3 min-w-0 break-words text-right md:text-left font-body text-text-secondary text-sm">{tx.buyer_email}</td>
                <td className="md:table-cell md:px-4 md:py-3 min-w-0 font-body text-text-muted text-sm">
                  {tx.order_type === 'COMPRA_DIRECTA' ? 'Directa' : 'Subasta'}
                </td>
                <td className="md:table-cell md:px-4 md:py-3 min-w-0 break-words text-right md:text-left font-body font-semibold text-oro text-sm">
                  {formatCurrency(parseFloat(tx.amount))}
                </td>
                <td className="md:table-cell md:px-4 md:py-3 min-w-0 space-y-1">
                  <span className={`rounded-tag px-2.5 py-0.5 font-body text-[11px] font-medium ${statusInfo.color}`}>
                    {statusInfo.label}
                  </span>
                  {POR_DEVOLVER.has(tx.status) && (
                    <button type="button" onClick={onDevolver} className="block font-body text-xs text-azul underline">
                      Registrar el reembolso
                    </button>
                  )}
                  {tx.refund_reference && (
                    <span className="block font-body text-xs text-text-muted">Ref. {tx.refund_reference}</span>
                  )}
                </td>
                <td className="md:table-cell md:px-4 md:py-3 min-w-0 break-words text-right md:text-left font-body text-text-muted text-sm">
                  {fecha(tx.created_at)}
                </td>
              </tr>
            )
          })}
        </tbody>
      </table>
    </div>
  )
}

export default function AdminTransactionsPage() {
  const [filtro, setFiltro] = useState<AdminTransactionFilter>('')
  const { data: transactions = [], isLoading } = useQuery({
    queryKey: ['admin-transactions', filtro],
    queryFn: () => getAdminTransactions(filtro),
    staleTime: 60 * 1000,
  })

  return (
    <>
      <AdminPageHeader title="Transacciones" subtitle="Auditoría de los pagos de la plataforma y cobros por devolver" />

      <FiltroSegmentado etiqueta="Estado" opciones={FILTROS} valor={filtro} onChange={setFiltro} className="mb-4" />

      <div>
        {isLoading ? (
          <div className="space-y-3">
            {Array.from({ length: 5 }).map((_, i) => (
              <div key={i} className="rounded-card border border-border bg-bg-card animate-pulse h-16" />
            ))}
          </div>
        ) : transactions.length === 0 ? (
          <div className="flex flex-col items-center gap-3 py-24 text-text-muted">
            <Receipt size={40} className="opacity-30" />
            <p className="font-body text-sm">
              {filtro === 'POR_DEVOLVER' ? 'No hay cobros por devolver.' : 'No hay transacciones registradas.'}
            </p>
          </div>
        ) : filtro === 'POR_DEVOLVER' ? (
          <ul className="space-y-3" aria-label="Cobros por devolver">
            {transactions.map((tx) => (
              <CobroPorDevolver key={tx.id} tx={tx} />
            ))}
          </ul>
        ) : (
          <Tabla transacciones={transactions} onDevolver={() => setFiltro('POR_DEVOLVER')} />
        )}
      </div>
    </>
  )
}
