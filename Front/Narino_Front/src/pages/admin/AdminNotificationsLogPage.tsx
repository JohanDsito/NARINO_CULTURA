import { useMemo, useState } from 'react'
import { useQuery } from '@tanstack/react-query'
import { format } from 'date-fns'
import { es } from 'date-fns/locale'
import { Bell } from 'lucide-react'

import { getAdminNotificationsLog } from '@/api/admin.api'
import { AdminPageHeader } from '@/components/admin/admin-page-header'
import { Button } from '@/components/ui/button'
import { Label } from '@/components/ui/label'
import { NOTIFICATION_LOG_STATUS } from '@/constants/labels'
import { NOTIFICATION_TYPES } from '@/constants/notifications'
import { TableHeaderCells } from '@/components/data'

/** Cuántas filas se pintan de una vez: el backend entrega el registro completo, sin paginar. */
export const LOG_PAGE_SIZE = 100

const ALL = ''

/** Etiqueta de un tipo de aviso; los que no van a la bandeja (p. ej. ARTWORK_SOLD, solo correo) muestran su código. */
function typeLabel(type: string): string {
  return (NOTIFICATION_TYPES as Record<string, { label: string }>)[type]?.label ?? type
}

const selectClass =
  'h-9 rounded-md border border-border bg-bg-card px-3 font-body text-sm text-text-primary focus:outline-none focus:ring-2 focus:ring-azul'

/** Registro de avisos del panel de administración: cada evento del sistema y si su correo salió. */
export default function AdminNotificationsLogPage() {
  const { data: log = [], isLoading, isError, refetch } = useQuery({
    queryKey: ['admin-notifications-log'],
    queryFn: () => getAdminNotificationsLog(),
    staleTime: 60 * 1000,
  })
  const [status, setStatus] = useState(ALL)
  const [type, setType] = useState(ALL)
  const [visible, setVisible] = useState(LOG_PAGE_SIZE)

  // Los tipos que de verdad aparecen en el registro, ordenados por su etiqueta
  const types = useMemo(
    () => [...new Set(log.map((n) => n.notification_type))].sort((a, b) => typeLabel(a).localeCompare(typeLabel(b), 'es')),
    [log],
  )
  const filtered = useMemo(
    () => log.filter((n) => (status === ALL || n.status === status) && (type === ALL || n.notification_type === type)),
    [log, status, type],
  )
  const shown = filtered.slice(0, visible)

  // Al cambiar un filtro se vuelve a la primera tanda
  const changeStatus = (value: string) => {
    setStatus(value)
    setVisible(LOG_PAGE_SIZE)
  }
  const changeType = (value: string) => {
    setType(value)
    setVisible(LOG_PAGE_SIZE)
  }

  return (
    <>
      <AdminPageHeader title="Registro de avisos" subtitle="Cada aviso del sistema y si su correo salió" />

      <div>
        {isLoading ? (
          <div className="space-y-3">
            {Array.from({ length: 5 }).map((_, i) => (
              <div key={i} className="rounded-card border border-border bg-bg-card animate-pulse h-12" />
            ))}
          </div>
        ) : isError ? (
          <div className="flex flex-col items-center gap-3 py-24 text-text-muted">
            <p className="font-body text-sm">No se pudo cargar el registro de avisos.</p>
            <Button variant="secondary" size="sm" onClick={() => refetch()}>
              Reintentar
            </Button>
          </div>
        ) : log.length === 0 ? (
          <div className="flex flex-col items-center gap-3 py-24 text-text-muted">
            <Bell size={40} className="opacity-30" />
            <p className="font-body text-sm">Todavía no hay avisos registrados.</p>
          </div>
        ) : (
          <>
            <div className="mb-4 flex flex-wrap items-end gap-4">
              <div className="space-y-1">
                <Label htmlFor="log-status">Estado</Label>
                <select id="log-status" className={selectClass} value={status} onChange={(e) => changeStatus(e.target.value)}>
                  <option value={ALL}>Todos</option>
                  {Object.entries(NOTIFICATION_LOG_STATUS).map(([value, { label }]) => (
                    <option key={value} value={value}>
                      {label}
                    </option>
                  ))}
                </select>
              </div>
              <div className="space-y-1">
                <Label htmlFor="log-type">Tipo</Label>
                <select id="log-type" className={selectClass} value={type} onChange={(e) => changeType(e.target.value)}>
                  <option value={ALL}>Todos</option>
                  {types.map((value) => (
                    <option key={value} value={value}>
                      {typeLabel(value)}
                    </option>
                  ))}
                </select>
              </div>
              <p className="font-body text-[13px] text-text-muted" role="status">
                Mostrando {shown.length} de {filtered.length}
              </p>
            </div>

            {filtered.length === 0 ? (
              <p className="py-16 text-center font-body text-sm text-text-muted">Ningún aviso coincide con los filtros.</p>
            ) : (
              <div className="overflow-hidden rounded-card border border-border">
                {/* En el celular cada fila es una tarjeta de dos columnas; desde md vuelve a ser la tabla */}
                <table className="block w-full text-left md:table">
                  <thead className="hidden border-b border-border bg-bg-card md:table-header-group">
                    <tr>
                      <TableHeaderCells columns={['Fecha', 'Tipo', 'Destinatario', 'Estado']} />
                    </tr>
                  </thead>
                  <tbody className="block divide-y divide-border md:table-row-group">
                    {shown.map((n) => {
                      const statusInfo = NOTIFICATION_LOG_STATUS[n.status] ?? {
                        label: n.status,
                        color: 'bg-bg-subtle text-text-muted',
                      }
                      return (
                        <tr key={n.id} className="grid grid-cols-2 items-center gap-x-3 gap-y-1 px-4 py-3 transition-colors hover:bg-bg-card/50 md:table-row md:p-0">
                          <td className="md:table-cell md:px-4 md:py-3 min-w-0 font-body text-text-muted text-sm whitespace-nowrap">
                            {format(new Date(n.sent_at), "d MMM yyyy, HH:mm", { locale: es })}
                          </td>
                          <td className="md:table-cell md:px-4 md:py-3 min-w-0 break-words text-right md:text-left">
                            <p className="font-body text-text-primary text-sm">{typeLabel(n.notification_type)}</p>
                            <p className="font-mono text-text-muted text-[11px]">{n.notification_type}</p>
                          </td>
                          <td className="md:table-cell md:px-4 md:py-3 min-w-0 font-body text-text-secondary text-sm">
                            {n.user_email ?? 'Sin destinatario'}
                          </td>
                          <td className="md:table-cell md:px-4 md:py-3 min-w-0 break-words text-right md:text-left">
                            <span className={`rounded-tag px-2.5 py-0.5 font-body text-[11px] font-medium ${statusInfo.color}`}>
                              {statusInfo.label}
                            </span>
                          </td>
                        </tr>
                      )
                    })}
                  </tbody>
                </table>
              </div>
            )}

            {shown.length < filtered.length && (
              <div className="mt-4 flex justify-center">
                <Button variant="secondary" size="sm" onClick={() => setVisible((v) => v + LOG_PAGE_SIZE)}>
                  Mostrar {Math.min(LOG_PAGE_SIZE, filtered.length - shown.length)} más
                </Button>
              </div>
            )}
          </>
        )}
      </div>
    </>
  )
}
