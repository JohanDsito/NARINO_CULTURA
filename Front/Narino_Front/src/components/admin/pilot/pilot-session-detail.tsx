import { useEffect, useState } from 'react'
import { useMutation, useQuery } from '@tanstack/react-query'
import { toast } from 'sonner'

import { deletePilotSession, downloadPilotPdf, getPilotSession, savePilotNote } from '@/api/pilot.api'
import { Button } from '@/components/ui/button'
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card'
import { Input } from '@/components/ui/input'
import { NOMBRE_ESTADO, resumen, segundosDeTarea, type SesionGuiada, type TareaGuiada } from '@/pilot/guia'
import { formatoReloj } from '@/pilot/sesion'
import { getApiErrorMessage } from '@/utils/apiError'

import { PilotIncidents } from './pilot-incidents'

/**
 * Una sesión guiada en vivo. Arriba, el QR y el enlace de un solo uso con que entra el participante (y el código de
 * respaldo). Luego cada tarea con lo que midió la plataforma y la nota del observador, los incidentes, las respuestas
 * y, al terminar, el PDF del participante.
 */
export function PilotSessionDetail({
  sesion,
  recibida,
  onCambio,
  onBorrada,
}: {
  sesion: SesionGuiada
  recibida: number
  onCambio: () => void
  onBorrada: () => void
}) {
  const [ahora, setAhora] = useState(() => Date.now())
  // El enlace y el QR solo vienen en el detalle; no cambian, así que se piden una vez
  const { data: conEnlace } = useQuery({
    queryKey: ['admin', 'pilot', 'session', sesion.id],
    queryFn: () => getPilotSession(sesion.id),
    staleTime: Infinity,
  })

  useEffect(() => {
    const reloj = window.setInterval(() => setAhora(Date.now()), 1000)
    return () => window.clearInterval(reloj)
  }, [])

  const borrar = useMutation({
    mutationFn: () => deletePilotSession(sesion.id),
    onSuccess: () => {
      toast.success(`Borramos la sesión ${sesion.code}.`)
      onBorrada()
    },
    onError: (error) => toast.error(getApiErrorMessage(error)),
  })
  const pdf = useMutation({
    mutationFn: () => downloadPilotPdf(sesion),
    onError: (error) => toast.error(getApiErrorMessage(error)),
  })

  const copiar = async (enlace: string) => {
    try {
      await navigator.clipboard.writeText(enlace)
      toast.success('Copiamos el enlace. Mándaselo al participante: sirve una sola vez.')
    } catch {
      toast.error('No se pudo copiar. Selecciona el enlace y cópialo a mano.')
    }
  }

  const confirmarBorrado = () => {
    if (window.confirm(`¿Borrar la sesión ${sesion.code}? Se pierden sus tiempos, notas, incidentes y respuestas.`)) borrar.mutate()
  }

  const respuesta = sesion.response

  return (
    <div className="flex flex-col gap-5">
      <Card>
        <CardHeader className="pb-3">
          <CardTitle nivel={2} className="text-lg">
            Sesión {sesion.code} · {sesion.profile} · {sesion.client}
          </CardTitle>
        </CardHeader>
        <CardContent className="flex flex-col gap-3">
          {sesion.warnings.length > 0 && (
            <ul aria-label="Avisos de la sesión" className="flex flex-col gap-1 rounded-md bg-naranja-tint p-3 text-sm text-text-primary">
              {sesion.warnings.map((aviso) => (
                <li key={aviso}>{aviso}</li>
              ))}
            </ul>
          )}
          {sesion.link_used ? (
            <p className="text-sm text-text-secondary">El participante ya entró con el enlace.</p>
          ) : conEnlace?.qr_data_uri && conEnlace.link_url ? (
            <div className="flex flex-col gap-2 sm:flex-row sm:items-center sm:gap-5">
              <img src={conEnlace.qr_data_uri} alt={`QR para entrar a la sesión ${sesion.code}`} className="h-44 w-44 rounded-card bg-white p-1" />
              <div className="flex min-w-0 flex-col gap-2">
                <p className="text-sm text-text-primary">
                  El participante escanea el QR con su celular (abre la app, o la web si no la tiene) y entra sin escribir nada. Sirve una sola vez, por 12 horas.
                </p>
                <p className="break-all font-mono text-xs text-text-secondary">{conEnlace.link_url}</p>
                <div>
                  <Button type="button" size="sm" variant="outline" onClick={() => void copiar(conEnlace.link_url as string)}>
                    Copiar enlace
                  </Button>
                </div>
              </div>
            </div>
          ) : (
            <p className="text-sm text-text-secondary">Cargando el QR…</p>
          )}
          <details className="text-sm">
            <summary className="cursor-pointer text-text-secondary">¿No funciona el QR?</summary>
            <p className="mt-2 font-mono text-3xl font-semibold tracking-widest text-text-primary" aria-label="Código de ingreso">
              {sesion.join_code}
            </p>
            <p className="text-text-secondary">
              Díctaselo al participante: entra con «Vengo a la prueba piloto», en el inicio de sesión. Sirve por 12 horas.
            </p>
          </details>
          <p className="text-sm text-text-primary">
            {resumen(sesion)} · Observa {sesion.observer}
          </p>
          <p className="text-sm text-text-secondary">
            {sesion.participant_email ? `Cuenta: ${sesion.participant_email}` : 'Aún no inicia sesión con su cuenta.'}
          </p>
        </CardContent>
      </Card>

      <ul className="flex flex-col gap-3" aria-label="Tareas">
        {sesion.tasks.map((t) => {
          const segundos = segundosDeTarea(t, sesion, recibida, ahora)
          const excedido = segundos !== null && segundos > t.max_seconds
          return (
            <li key={t.id} className="flex flex-col gap-2 rounded-card border border-border bg-bg-card p-4" aria-label={`${t.id}: ${t.name}`}>
              <div className="flex flex-wrap items-center justify-between gap-2">
                <p className="font-medium text-text-primary">
                  {t.id} · {t.name}
                </p>
                <span className="text-sm text-text-secondary">{NOMBRE_ESTADO[t.status]}</span>
              </div>
              <div className="flex flex-wrap items-center gap-x-5 gap-y-1 text-sm text-text-secondary">
                <span className={`text-xl font-semibold tabular-nums ${excedido ? 'text-error' : 'text-text-primary'}`} aria-label={`Tiempo de ${t.id}`}>
                  {formatoReloj(segundos)}
                </span>
                <span>de {formatoReloj(t.max_seconds)}</span>
                <span>Ayudas: {t.helps}</span>
                <span>Errores: {t.errors}</span>
                <span aria-label={`Resultado de ${t.id}`}>Resultado: {t.result || '–'}</span>
              </div>
              {t.detail && <p className="text-sm text-text-secondary">{t.detail}</p>}
              <NotaDeTarea sesion={sesion.id} tarea={t} />
            </li>
          )
        })}
      </ul>

      <PilotIncidents sesion={sesion.id} tareas={sesion.tasks.map((t) => t.id)} incidentes={sesion.incidents} onCambio={onCambio} />

      <Card>
        <CardHeader className="pb-3">
          <CardTitle nivel={2} className="text-lg">Consentimiento y cuestionario</CardTitle>
        </CardHeader>
        <CardContent className="flex flex-col gap-1 text-sm text-text-primary">
          {respuesta?.consented_at ? (
            <p>
              {respuesta.personal_data_erased
                ? 'Firmó el consentimiento. Su nombre, documento y firma ya se borraron.'
                : `Firmó el consentimiento: ${respuesta.full_name}, documento ${respuesta.document}${respuesta.has_signature ? ', con su firma' : ''}.`}
            </p>
          ) : (
            <p>Todavía no firma el consentimiento.</p>
          )}
          {respuesta?.answered_at ? (
            <p>
              Respondió el cuestionario. Puntaje SUS: {respuesta.sus_score ?? '–'}
              {respuesta.sus_interpretation && ` (${respuesta.sus_interpretation})`}.
            </p>
          ) : (
            <p className="text-text-secondary">El cuestionario se responde al terminar las tareas.</p>
          )}
        </CardContent>
      </Card>

      <Card>
        <CardHeader className="pb-3">
          <CardTitle nivel={2} className="text-lg">Cerrar la sesión</CardTitle>
        </CardHeader>
        <CardContent className="flex flex-wrap gap-3">
          <Button type="button" disabled={pdf.isPending} onClick={() => pdf.mutate()}>
            {pdf.isPending ? 'Preparando…' : 'Descargar el PDF'}
          </Button>
          <Button type="button" variant="outline" disabled={borrar.isPending} onClick={confirmarBorrado}>
            Borrar la sesión
          </Button>
        </CardContent>
      </Card>
    </div>
  )
}

/** La nota del observador en una tarea: se guarda en la base al salir del campo, si cambió. */
function NotaDeTarea({ sesion, tarea }: { sesion: string; tarea: TareaGuiada }) {
  const guardada = tarea.note ?? ''
  const [nota, setNota] = useState(guardada)
  const guardar = useMutation({
    mutationFn: (texto: string) => savePilotNote(sesion, tarea.id, texto),
    onError: (error) => toast.error(getApiErrorMessage(error)),
  })
  return (
    <Input
      aria-label={`Qué pasó en ${tarea.id}`}
      placeholder="Qué pasó o frase del participante"
      value={nota}
      maxLength={1000}
      onChange={(e) => setNota(e.target.value)}
      onBlur={() => {
        if (nota.trim() !== guardada) guardar.mutate(nota.trim())
      }}
    />
  )
}
