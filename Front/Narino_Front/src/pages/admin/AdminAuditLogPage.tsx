import { useState } from 'react'
import { useInfiniteQuery } from '@tanstack/react-query'
import { format } from 'date-fns'
import { es } from 'date-fns/locale'
import { ScrollText } from 'lucide-react'

import { getAuditLog } from '@/api/admin.api'
import { AdminPageHeader } from '@/components/admin/admin-page-header'
import { TableHeaderCells } from '@/components/data'
import { Button } from '@/components/ui/button'
import { Label } from '@/components/ui/label'
import { AUDIT_ACTIONS, cambiosDeAuditoria, type AuditAction } from '@/constants/auditoria'

const selectClass =
  'h-9 rounded-md border border-border bg-bg-card px-3 font-body text-sm text-text-primary focus:outline-none focus:ring-2 focus:ring-azul'

/** Registro de auditoría (HU-07, HU-31, HU-42): quién de la administración hizo qué, sobre qué y qué cambió. Solo se lee. */
export default function AdminAuditLogPage() {
  const [action, setAction] = useState<AuditAction | ''>('')
  const query = useInfiniteQuery({
    queryKey: ['admin-audit-log', action],
    queryFn: ({ pageParam }) => getAuditLog({ action, page: pageParam }),
    initialPageParam: 1,
    getNextPageParam: (lastPage, pages) => (lastPage.next ? pages.length + 1 : undefined),
  })
  const entradas = query.data?.pages.flatMap((page) => page.results) ?? []
  const total = query.data?.pages[0]?.count ?? 0

  return (
    <>
      <AdminPageHeader
        title="Registro de auditoría"
        subtitle="Cada cambio que hace la administración: roles, moderación, reembolsos y pagos"
      />

      <div className="mb-4 flex flex-wrap items-end gap-4">
        <div className="space-y-1">
          <Label htmlFor="audit-action">Acción</Label>
          <select
            id="audit-action"
            className={selectClass}
            value={action}
            onChange={(e) => setAction(e.target.value as AuditAction | '')}
          >
            <option value="">Todas</option>
            {Object.entries(AUDIT_ACTIONS).map(([value, label]) => (
              <option key={value} value={value}>
                {label}
              </option>
            ))}
          </select>
        </div>
        {query.isSuccess && (
          <p className="font-body text-[13px] text-text-muted" role="status">
            Mostrando {entradas.length} de {total}
          </p>
        )}
      </div>

      {query.isPending ? (
        <div className="space-y-3">
          {Array.from({ length: 5 }).map((_, i) => (
            <div key={i} className="rounded-card border border-border bg-bg-card animate-pulse h-12" />
          ))}
        </div>
      ) : query.isError ? (
        <div className="flex flex-col items-center gap-3 py-24 text-text-muted">
          <p className="font-body text-sm">No se pudo cargar el registro de auditoría.</p>
          <Button variant="secondary" size="sm" onClick={() => query.refetch()}>
            Reintentar
          </Button>
        </div>
      ) : entradas.length === 0 ? (
        <div className="flex flex-col items-center gap-3 py-24 text-text-muted">
          <ScrollText size={40} className="opacity-30" />
          <p className="font-body text-sm">
            {action ? 'Ninguna entrada con esa acción.' : 'Todavía no hay cambios registrados.'}
          </p>
        </div>
      ) : (
        <>
          <div className="overflow-hidden rounded-card border border-border">
            {/* En el celular cada fila es una tarjeta; desde md vuelve a ser la tabla */}
            <table className="block w-full text-left md:table">
              <thead className="hidden border-b border-border bg-bg-card md:table-header-group">
                <tr>
                  <TableHeaderCells columns={['Fecha', 'Quién', 'Qué hizo', 'Sobre qué', 'Cambios']} />
                </tr>
              </thead>
              <tbody className="block divide-y divide-border md:table-row-group">
                {entradas.map((e) => {
                  const cambios = cambiosDeAuditoria(e.changes)
                  return (
                    <tr key={e.id} className="grid grid-cols-1 gap-1 px-4 py-3 md:table-row md:p-0">
                      <td className="md:table-cell md:px-4 md:py-3 font-body text-text-muted text-sm whitespace-nowrap">
                        {format(new Date(e.created_at), 'd MMM yyyy, HH:mm', { locale: es })}
                      </td>
                      <td className="md:table-cell md:px-4 md:py-3 min-w-0 break-words font-body text-text-secondary text-sm">
                        {e.actor_email}
                      </td>
                      <td className="md:table-cell md:px-4 md:py-3 font-body text-text-primary text-sm">{e.action_label}</td>
                      <td className="md:table-cell md:px-4 md:py-3 min-w-0 break-words font-body text-sm">
                        <span className="text-text-primary">{e.target_label}</span>
                        <span className="block text-text-muted text-[12px] first-letter:uppercase">{e.target_type}</span>
                      </td>
                      <td className="md:table-cell md:px-4 md:py-3 min-w-0 break-words font-body text-text-secondary text-sm">
                        {cambios.map((c) => (
                          <p key={c}>{c}</p>
                        ))}
                        {e.detail && <p className="text-text-muted">{e.detail}</p>}
                        {cambios.length === 0 && !e.detail && <span className="text-text-muted">—</span>}
                      </td>
                    </tr>
                  )
                })}
              </tbody>
            </table>
          </div>
          {query.hasNextPage && (
            <div className="mt-4 flex justify-center">
              <Button
                variant="secondary"
                size="sm"
                disabled={query.isFetchingNextPage}
                onClick={() => query.fetchNextPage()}
              >
                {query.isFetchingNextPage ? 'Cargando…' : 'Cargar más'}
              </Button>
            </div>
          )}
        </>
      )}
    </>
  )
}
