import { useQuery } from '@tanstack/react-query'
import { format } from 'date-fns'
import { es } from 'date-fns/locale'
import { Receipt } from 'lucide-react'
import { getAdminTransactions } from '@/api/admin.api'
import { AdminPageHeader } from '@/components/admin/admin-page-header'
import { TRANSACTION_STATUS_LABELS } from '@/constants/labels'
import { formatCurrency } from '@/utils'
import { TableHeaderCells } from '@/components/data'

export default function AdminTransactionsPage() {
  const { data: transactions = [], isLoading } = useQuery({
    queryKey: ['admin-transactions'],
    queryFn: () => getAdminTransactions(),
    staleTime: 60 * 1000,
  })

  return (
    <>
      <AdminPageHeader title="Transacciones" subtitle="Auditoría de los pagos de la plataforma" />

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
            <p className="font-body text-sm">No hay transacciones registradas.</p>
          </div>
        ) : (
          <div className="overflow-hidden rounded-card border border-border">
            {/* En el celular cada fila es una tarjeta de dos columnas; desde md vuelve a ser la tabla */}
            <table className="block w-full text-left md:table">
              <thead className="hidden border-b border-border bg-bg-card md:table-header-group">
                <tr>
                  <TableHeaderCells columns={['Orden', 'Comprador', 'Tipo', 'Monto', 'Pago', 'Fecha']} />
                </tr>
              </thead>
              <tbody className="block divide-y divide-border md:table-row-group">
                {transactions.map((tx) => {
                  const statusInfo = TRANSACTION_STATUS_LABELS[tx.status] ?? { label: tx.status, color: '' }
                  return (
                    <tr key={tx.id} className="grid grid-cols-2 items-center gap-x-3 gap-y-1 px-4 py-3 transition-colors hover:bg-bg-card/50 md:table-row md:p-0">
                      <td className="md:table-cell md:px-4 md:py-3 min-w-0 font-mono text-text-primary text-sm">
                        #{tx.order_id.slice(0, 8).toUpperCase()}
                      </td>
                      <td className="md:table-cell md:px-4 md:py-3 min-w-0 break-words text-right md:text-left font-body text-text-secondary text-sm">{tx.buyer_email}</td>
                      <td className="md:table-cell md:px-4 md:py-3 min-w-0 font-body text-text-muted text-sm">
                        {tx.order_type === 'COMPRA_DIRECTA' ? 'Directa' : 'Subasta'}
                      </td>
                      <td className="md:table-cell md:px-4 md:py-3 min-w-0 break-words text-right md:text-left font-body font-semibold text-oro text-sm">
                        {formatCurrency(parseFloat(tx.amount))}
                      </td>
                      <td className="md:table-cell md:px-4 md:py-3 min-w-0">
                        <span className={`rounded-tag px-2.5 py-0.5 font-body text-[11px] font-medium ${statusInfo.color}`}>
                          {statusInfo.label}
                        </span>
                      </td>
                      <td className="md:table-cell md:px-4 md:py-3 min-w-0 break-words text-right md:text-left font-body text-text-muted text-sm">
                        {tx.created_at
                          ? format(new Date(tx.created_at), 'd MMM yyyy', { locale: es })
                          : '—'}
                      </td>
                    </tr>
                  )
                })}
              </tbody>
            </table>
          </div>
        )}
      </div>
    </>
  )
}
