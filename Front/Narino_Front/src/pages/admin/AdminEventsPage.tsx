import { useState, type ReactNode } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { format } from 'date-fns'
import { es } from 'date-fns/locale'
import { CheckCircle, MapPin, Ticket, Trash2, XCircle } from 'lucide-react'
import { toast } from 'sonner'

import { approveEvent, getApprovedEvents, rejectEvent } from '@/api/admin.api'
import { AdminPageHeader } from '@/components/admin/admin-page-header'
import { FiltroSegmentado } from '@/components/admin/filtro-segmentado'
import { eventosPendientes } from '@/components/admin/pendientes'
import { Button } from '@/components/ui/button'
import { Badge } from '@/components/ui/badge'
import { Card, CardContent } from '@/components/ui/card'
import { ConfirmDialog } from '@/components/ui/confirm-dialog'
import { EventCalendar } from '@/components/events'
import { eventType } from '@/constants/labels'
import type { Event } from '@/api/events.api'

type Seccion = 'pendientes' | 'publicados' | 'calendario'

/** Quitar un evento: rechazar uno pendiente o retirar uno ya publicado (el backend usa el mismo endpoint). */
type Retiro = { evento: Event; publicado: boolean }

const fechaHora = (iso: string) => (iso ? format(new Date(iso), 'd MMM yyyy, HH:mm', { locale: es }) : '—')
const organizador = (ev: Event) => `${ev.organizer.first_name} ${ev.organizer.last_name}`.trim()

function Vacio({ icono: Icono, titulo, texto }: { icono: typeof Ticket; titulo?: string; texto: string }) {
  return (
    <Card className="p-0 md:p-0">
      <CardContent className="flex flex-col items-center gap-3 py-12 text-center">
        <Icono size={36} className="text-verde opacity-60" aria-hidden />
        {titulo && <p className="font-medium text-text-primary">{titulo}</p>}
        <p className="text-sm text-text-secondary">{texto}</p>
      </CardContent>
    </Card>
  )
}

function Cargando() {
  return (
    <div className="space-y-3">
      {Array.from({ length: 3 }).map((_, i) => (
        <div key={i} className="h-24 animate-pulse rounded-xl border border-border bg-bg-subtle" />
      ))}
    </div>
  )
}

/** Tarjeta de un evento: flyer, datos y, a la derecha (abajo en el celular), sus acciones. */
function EventoCard({ ev, children }: { ev: Event; children: ReactNode }) {
  return (
    <Card className="p-0 md:p-0">
      <CardContent className="flex flex-col gap-4 p-4 sm:flex-row sm:items-center">
        {ev.image_url && (
          <img src={ev.image_url} alt={ev.title} className="h-20 w-20 flex-none rounded-lg object-cover sm:h-16 sm:w-16" />
        )}
        <div className="min-w-0 flex-1 space-y-1">
          <div className="flex flex-wrap items-center gap-2">
            <p className="font-semibold text-text-primary">{ev.title}</p>
            <Badge variant="secondary" className="text-[10px]">
              {eventType(ev.event_type).label}
            </Badge>
          </div>
          <div className="flex flex-wrap gap-x-3 gap-y-1 text-xs text-text-secondary">
            <span className="flex items-center gap-1">
              <MapPin size={11} aria-hidden />
              {ev.location}
            </span>
            <span>{fechaHora(ev.start_date)}</span>
            <span>Por: {organizador(ev)}</span>
          </div>
          {ev.description && <p className="line-clamp-1 text-xs text-text-secondary">{ev.description}</p>}
        </div>
        <div className="flex flex-none items-center gap-2">{children}</div>
      </CardContent>
    </Card>
  )
}

export default function AdminEventsPage() {
  const queryClient = useQueryClient()
  const [seccion, setSeccion] = useState<Seccion>('pendientes')
  const [retiro, setRetiro] = useState<Retiro | null>(null)

  const { data: pendingEvents = [], isLoading } = useQuery(eventosPendientes)
  const { data: approvedEvents = [], isLoading: isLoadingApproved } = useQuery({
    queryKey: ['admin-approved-events'],
    queryFn: () => getApprovedEvents(),
    staleTime: 0,
    refetchInterval: 30_000,
  })

  const refrescar = async () => {
    await queryClient.invalidateQueries({ queryKey: ['admin-pending-events'] })
    await queryClient.invalidateQueries({ queryKey: ['admin-approved-events'] })
    await queryClient.invalidateQueries({ queryKey: ['admin-metrics'] })
  }

  const approveMutation = useMutation({
    mutationFn: approveEvent,
    onSuccess: async () => {
      await refrescar()
      toast.success('Evento aprobado y publicado en el calendario.')
    },
    onError: () => toast.error('No se pudo aprobar el evento.'),
  })

  const removeMutation = useMutation({
    mutationFn: (r: Retiro) => rejectEvent(r.evento.id),
    onSuccess: async (_data, r) => {
      await refrescar()
      toast.success(r.publicado ? 'Evento eliminado.' : 'Evento rechazado y eliminado.')
    },
    onError: (_error, r) => toast.error(r.publicado ? 'No se pudo eliminar el evento.' : 'No se pudo rechazar el evento.'),
    onSettled: () => setRetiro(null),
  })

  const ocupado = approveMutation.isPending || removeMutation.isPending

  return (
    <>
      <AdminPageHeader title="Eventos" subtitle="Aprueba lo que proponen artistas y gestores, y supervisa lo publicado" />

      <FiltroSegmentado
        etiqueta="Sección"
        className="mb-5"
        valor={seccion}
        onChange={setSeccion}
        opciones={[
          { valor: 'pendientes', etiqueta: 'Por aprobar', cuenta: pendingEvents.length },
          { valor: 'publicados', etiqueta: 'Publicados', cuenta: approvedEvents.length },
          { valor: 'calendario', etiqueta: 'Calendario' },
        ]}
      />

      {seccion === 'pendientes' &&
        (isLoading ? (
          <Cargando />
        ) : pendingEvents.length === 0 ? (
          <Vacio icono={CheckCircle} titulo="Todo al día" texto="No hay eventos pendientes de aprobación." />
        ) : (
          <div className="space-y-3">
            {pendingEvents.map((ev) => (
              <EventoCard key={ev.id} ev={ev}>
                <Button
                  size="sm"
                  className="gap-1.5 bg-verde-fill text-on-verde hover:bg-verde-fill/90"
                  disabled={ocupado}
                  onClick={() => approveMutation.mutate(ev.id)}
                >
                  <CheckCircle size={13} aria-hidden />
                  Aprobar
                </Button>
                <Button
                  variant="outline"
                  size="sm"
                  className="gap-1.5 border-error/40 text-error hover:bg-error/10"
                  disabled={ocupado}
                  onClick={() => setRetiro({ evento: ev, publicado: false })}
                >
                  <XCircle size={13} aria-hidden />
                  Rechazar
                </Button>
              </EventoCard>
            ))}
          </div>
        ))}

      {seccion === 'publicados' &&
        (isLoadingApproved ? (
          <Cargando />
        ) : approvedEvents.length === 0 ? (
          <Vacio icono={Ticket} texto="No hay eventos publicados." />
        ) : (
          <div className="space-y-3">
            {approvedEvents.map((ev) => (
              <EventoCard key={ev.id} ev={ev}>
                <Button
                  variant="ghost"
                  size="sm"
                  className="gap-1.5 text-error hover:bg-error/10 hover:text-error"
                  disabled={ocupado}
                  onClick={() => setRetiro({ evento: ev, publicado: true })}
                >
                  <Trash2 size={13} aria-hidden />
                  Eliminar
                </Button>
              </EventoCard>
            ))}
          </div>
        ))}

      {/* La página ya tiene su título: el calendario va sin el suyo («Agenda cultural / Eventos») */}
      {seccion === 'calendario' && <EventCalendar showCreateButton conEncabezado={false} />}

      <ConfirmDialog
        open={retiro !== null}
        title={retiro?.publicado ? 'Eliminar evento publicado' : 'Rechazar evento'}
        description={
          retiro && (
            <p>
              ¿{retiro.publicado ? 'Eliminar el evento publicado' : 'Rechazar y eliminar el evento'}{' '}
              <strong>{retiro.evento.title}</strong>? Esta acción no se puede deshacer.
            </p>
          )
        }
        confirmLabel={removeMutation.isPending ? 'Guardando…' : retiro?.publicado ? 'Eliminar' : 'Rechazar'}
        tone="danger"
        isPending={removeMutation.isPending}
        onConfirm={() => removeMutation.mutate(retiro!)}
        onCancel={() => setRetiro(null)}
      />
    </>
  )
}
