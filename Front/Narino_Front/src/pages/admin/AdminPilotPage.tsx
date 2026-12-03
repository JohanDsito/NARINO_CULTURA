import { useState } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { toast } from 'sonner'

import { downloadPilotResults, erasePilotPersonalData, getPilotSessions } from '@/api/pilot.api'
import { PilotNewSessionForm } from '@/components/admin/pilot/pilot-new-session-form'
import { PilotSessionDetail } from '@/components/admin/pilot/pilot-session-detail'
import { AdminPageHeader } from '@/components/admin/admin-page-header'
import { Button } from '@/components/ui/button'
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card'
import { ConfirmDialog } from '@/components/ui/confirm-dialog'
import { resumen, type SesionGuiada } from '@/pilot/guia'
import { getApiErrorMessage } from '@/utils/apiError'

const CLAVE = ['admin', 'pilot', 'sessions'] as const

/**
 * Consola de la prueba piloto guiada (Apéndice C, V-0025, #515): el observador crea la sesión de cada participante,
 * que entra con el QR; firma el consentimiento, sigue las tareas en su propia sesión y responde el cuestionario. La
 * plataforma mide tiempos, ayudas, errores y resultados, que aquí se ven en vivo, con las notas y los incidentes del
 * observador. Al final salen el PDF de cada participante y el `.xlsx` de resultados, sin Google.
 */
export default function AdminPilotPage() {
  const queryClient = useQueryClient()
  const [elegida, setElegida] = useState<string | null>(null)
  const { data: sesiones, dataUpdatedAt, error, isLoading } = useQuery({
    queryKey: CLAVE,
    queryFn: getPilotSessions,
    // En vivo: lo que el participante hace en su celular aparece aquí en pocos segundos
    refetchInterval: 5_000,
  })
  const actual = sesiones?.find((s) => s.id === elegida)
  const [borrarDatos, setBorrarDatos] = useState(false)

  const resultados = useMutation({
    mutationFn: downloadPilotResults,
    onError: (e) => toast.error(getApiErrorMessage(e)),
  })
  const borrar = useMutation({
    mutationFn: erasePilotPersonalData,
    onSuccess: (n) => {
      setBorrarDatos(false)
      toast.success(n ? `Borramos los datos personales de ${n} participante(s).` : 'No había datos personales por borrar.')
      void queryClient.invalidateQueries({ queryKey: CLAVE })
    },
    onError: (e) => toast.error(getApiErrorMessage(e)),
  })
  const recargar = () => void queryClient.invalidateQueries({ queryKey: CLAVE })

  const creada = (sesion: SesionGuiada) => {
    queryClient.setQueryData<SesionGuiada[]>(CLAVE, (antes) => [sesion, ...(antes ?? [])])
    void queryClient.invalidateQueries({ queryKey: CLAVE })
    setElegida(sesion.id)
  }

  const borrada = () => {
    setElegida(null)
    void queryClient.invalidateQueries({ queryKey: CLAVE })
  }

  return (
    <>
      <AdminPageHeader
        title="Monitoreo del piloto"
        subtitle="Cada participante sigue las tareas en su sesión; la plataforma mide tiempos, ayudas y errores"
        actions={
          <>
            <Button type="button" variant="outline" size="sm" disabled={resultados.isPending} onClick={() => resultados.mutate()}>
              {resultados.isPending ? 'Preparando…' : 'Descargar resultados (.xlsx)'}
            </Button>
            <Button type="button" variant="ghost" size="sm" onClick={() => setBorrarDatos(true)}>
              Borrar datos personales del piloto
            </Button>
          </>
        }
      />
      <ConfirmDialog
        open={borrarDatos}
        title="Borrar datos personales del piloto"
        description="Se borran el nombre, el documento y la firma de todos los participantes. Las cifras por código (P01…) se quedan. Hazlo al terminar el estudio: no se puede deshacer."
        confirmLabel="Borrar"
        tone="danger"
        isPending={borrar.isPending}
        onConfirm={() => borrar.mutate()}
        onCancel={() => setBorrarDatos(false)}
      />
      <div className="flex flex-col gap-5">
        <PilotNewSessionForm onCreada={creada} />

        <Card>
          <CardHeader className="pb-3">
            <CardTitle nivel={2} className="text-lg">Sesiones</CardTitle>
          </CardHeader>
          <CardContent>
            {isLoading && <p className="text-sm text-text-secondary">Cargando las sesiones…</p>}
            {error && (
              <p role="alert" className="text-sm text-error">
                {getApiErrorMessage(error)}
              </p>
            )}
            {sesiones?.length === 0 && <p className="text-sm text-text-secondary">Aún no hay sesiones.</p>}
            {sesiones && sesiones.length > 0 && (
              <ul className="flex flex-col gap-2" aria-label="Sesiones">
                {sesiones.map((s) => (
                  <li key={s.id}>
                    <button
                      type="button"
                      aria-pressed={s.id === elegida}
                      onClick={() => setElegida(s.id)}
                      className={`w-full rounded-card border px-4 py-3 text-left text-sm transition-colors ${
                        s.id === elegida ? 'border-oro bg-oro-tint' : 'border-border hover:border-oro'
                      }`}
                    >
                      <span className="font-medium text-text-primary">
                        {s.code} · {s.profile} · {s.client}
                      </span>
                      <span className="text-text-secondary"> — {resumen(s)}</span>
                    </button>
                  </li>
                ))}
              </ul>
            )}
          </CardContent>
        </Card>

        {actual && <PilotSessionDetail key={actual.id} sesion={actual} recibida={dataUpdatedAt} onCambio={recargar} onBorrada={borrada} />}
      </div>
    </>
  )
}
