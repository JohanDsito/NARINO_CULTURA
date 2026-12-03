import { useState } from 'react'
import { useQuery, useQueryClient } from '@tanstack/react-query'

import { getPilotSessions } from '@/api/pilot.api'
import { PilotNewSessionForm } from '@/components/admin/pilot/pilot-new-session-form'
import { PilotSessionDetail } from '@/components/admin/pilot/pilot-session-detail'
import { PageShell } from '@/components/layout/page-shell'
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card'
import { resumen, type SesionGuiada } from '@/pilot/guia'
import { getApiErrorMessage } from '@/utils/apiError'

const CLAVE = ['admin', 'pilot', 'sessions'] as const

/**
 * Consola de la prueba piloto guiada (Apéndice C, V-0025): el observador crea la sesión de cada participante y le
 * dicta el código de ingreso; el participante sigue las tareas en su propia sesión y la plataforma mide tiempos,
 * ayudas, errores y resultados, que aquí se ven en vivo. El observador agrega notas e incidentes y envía a la hoja.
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
    <div className="min-h-screen pt-16">
      <PageShell title="Monitoreo del piloto" subtitle="Cada participante sigue las tareas en su sesión; la plataforma mide tiempos, ayudas y errores" />
      <div className="mx-auto flex max-w-5xl flex-col gap-5 px-6 py-8">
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

        {actual && <PilotSessionDetail key={actual.id} sesion={actual} recibida={dataUpdatedAt} onBorrada={borrada} />}
      </div>
    </div>
  )
}
