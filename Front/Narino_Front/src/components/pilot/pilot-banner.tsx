import { useEffect, useRef, useState } from 'react'
import { useMutation, useQueryClient } from '@tanstack/react-query'
import { Link } from 'react-router-dom'

import { pilotAction, type AccionPiloto } from '@/api/pilot.api'
import { DatosDeLaTarea } from '@/components/pilot/datos-de-la-tarea'
import { Button } from '@/components/ui/button'
import { SIN_CONEXION_PILOTO, clavePiloto, usePilotSession } from '@/hooks/usePilot'
import { escucharRechazos } from '@/pilot/errores'
import { segundosDesde, tareaActual, type SesionParticipante, type TareaGuiada } from '@/pilot/guia'
import { formatoReloj } from '@/pilot/sesion'
import { useAuthStore } from '@/store/authStore'
import { usePilotStore } from '@/store/pilotStore'
import { getServerDetail } from '@/utils/apiError'

/**
 * La franja de la prueba piloto guiada, abajo en todas las páginas mientras el navegador está en el modo piloto. Primero
 * lleva al consentimiento; luego muestra la tarea que sigue con su instrucción, el tiempo y los botones del
 * participante (la plataforma detecta sola cuándo termina cada tarea), y al final lleva al cuestionario. Es la misma
 * franja de la app.
 */
export function PilotBanner() {
  const { codigo, sesion, recibida } = usePilotSession()
  if (!codigo || !sesion) return null
  return <Franja codigo={codigo} sesion={sesion} recibida={recibida} />
}

function Franja({ codigo, sesion, recibida }: { codigo: string; sesion: SesionParticipante; recibida: number }) {
  const queryClient = useQueryClient()
  const salir = usePilotStore((s) => s.salir)
  const busquedas = usePilotStore((s) => s.busquedas)
  const usuario = useAuthStore((s) => s.user?.id ?? null)
  const [error, setError] = useState<string | null>(null)

  const opciones = {
    mutationFn: (accion: AccionPiloto) => pilotAction(codigo, accion),
    onSuccess: (nueva: SesionParticipante) => {
      setError(null)
      queryClient.setQueryData(clavePiloto(codigo), nueva)
    },
    onError: (e: unknown) => setError(getServerDetail(e) ?? SIN_CONEXION_PILOTO),
  }
  // Los botones del participante van uno a la vez: dos toques seguidos no cuentan dos ayudas
  const boton = useMutation(opciones)
  // Lo que la franja manda sola: los errores, la búsqueda de la T4 y enlazar la cuenta
  const { mutate: mandar } = useMutation(opciones)

  const tarea = tareaActual(sesion)
  const corriendo = tarea?.status === 'en_curso'

  // Al iniciar sesión en el modo piloto, la prueba queda a nombre de esa cuenta (una vez por cuenta)
  useEffect(() => {
    if (usuario !== null && !sesion.linked) mandar('link')
  }, [usuario, sesion.linked, mandar])

  // Cada dato que la plataforma rechaza durante una tarea es un error
  useEffect(() => {
    if (!corriendo) return
    return escucharRechazos(() => mandar('error'))
  }, [corriendo, mandar])

  // La búsqueda de músicos en lenguaje natural con resultados es la segunda parte de la T4
  const busquedasVistas = useRef(busquedas)
  useEffect(() => {
    if (busquedas === busquedasVistas.current) return
    busquedasVistas.current = busquedas
    if (corriendo && tarea.id === 'T4') mandar('search')
  }, [busquedas, corriendo, tarea, mandar])

  const total = sesion.tasks.length
  const numero = tarea ? sesion.tasks.indexOf(tarea) + 1 : total

  return (
    <section aria-label="Prueba piloto" className="sticky bottom-0 z-40 max-h-[50vh] overflow-y-auto border-t border-border bg-bg-card shadow-lg">
      {/* A la derecha queda espacio para el botón del asistente */}
      <div className="mx-auto flex max-w-5xl flex-col gap-2 py-3 pl-4 pr-20 md:pr-28">
        <p className="text-xs font-medium text-text-secondary">
          {tarea && sesion.consented ? `Prueba piloto · Tarea ${numero} de ${total}` : `Prueba piloto ${sesion.code}`}
        </p>
        {!sesion.consented ? (
          <>
            <p className="text-sm text-text-primary">Antes de empezar, lea y firme el consentimiento informado.</p>
            <div>
              <Button asChild size="sm">
                <Link to="/piloto/consentimiento">Leer y firmar</Link>
              </Button>
            </div>
          </>
        ) : tarea ? (
          <Tarea
            key={tarea.id}
            tarea={tarea}
            sesion={sesion}
            recibida={recibida}
            ocupado={boton.isPending}
            accion={(a) => boton.mutate(a)}
          />
        ) : !sesion.answered ? (
          <>
            <p className="text-sm text-text-primary">Terminaste las tareas. Ahora responde el cuestionario: son unos minutos.</p>
            <div>
              <Button asChild size="sm">
                <Link to="/piloto/cuestionario">Responder el cuestionario</Link>
              </Button>
            </div>
          </>
        ) : (
          <>
            <p className="text-sm text-text-primary">Terminaste la prueba. ¡Gracias por participar!</p>
            <div>
              <Button type="button" variant="outline" size="sm" onClick={salir}>
                Salir del modo piloto
              </Button>
            </div>
          </>
        )}
        {error && (
          <p role="alert" className="text-sm text-error">
            {error}
          </p>
        )}
      </div>
    </section>
  )
}

/** La tarea actual. Lleva la llave de la tarea: al pasar a otra se oculta la instrucción y se olvida la confirmación. */
function Tarea({
  tarea,
  sesion,
  recibida,
  ocupado,
  accion,
}: {
  tarea: TareaGuiada
  sesion: SesionParticipante
  recibida: number
  ocupado: boolean
  accion: (a: AccionPiloto) => void
}) {
  const [verInstruccion, setVerInstruccion] = useState(false)
  const [confirmarNoPude, setConfirmarNoPude] = useState(false)
  const [ahora, setAhora] = useState(() => Date.now())
  const corriendo = tarea.status === 'en_curso'

  // El reloj solo corre mientras la tarea está en curso
  useEffect(() => {
    if (!corriendo) return
    const reloj = window.setInterval(() => setAhora(Date.now()), 1000)
    return () => window.clearInterval(reloj)
  }, [corriendo])

  if (!corriendo) {
    return (
      <>
        <p className="font-medium text-text-primary">{tarea.name}</p>
        <p className="text-sm text-text-primary">{tarea.instruction}</p>
        {tarea.data && <DatosDeLaTarea datos={tarea.data} />}
        <div>
          <Button type="button" size="sm" disabled={ocupado} onClick={() => accion('start')}>
            Empezar
          </Button>
        </div>
      </>
    )
  }

  // Una tarea en curso siempre trae su inicio (el backend la marca en curso al guardarlo)
  const segundos = segundosDesde(tarea.started_at!, sesion, recibida, ahora)
  const tiempo = segundos > tarea.max_seconds ? 'Se acabó el tiempo' : `${formatoReloj(segundos)} de ${formatoReloj(tarea.max_seconds)}`

  return (
    <>
      <div className="flex flex-wrap items-center justify-between gap-2">
        <p className="font-medium text-text-primary">{tarea.name}</p>
        <span className="text-sm tabular-nums text-text-secondary">{tiempo}</span>
      </div>
      <div>
        <Button type="button" variant="ghost" size="sm" aria-expanded={verInstruccion} onClick={() => setVerInstruccion((v) => !v)}>
          {verInstruccion ? 'Ocultar la instrucción' : 'Ver la instrucción'}
        </Button>
      </div>
      {verInstruccion && <p className="text-sm text-text-primary">{tarea.instruction}</p>}
      {/* Los datos se ven siempre mientras la tarea está en curso, aunque la instrucción esté oculta */}
      {tarea.data && <DatosDeLaTarea datos={tarea.data} />}
      {confirmarNoPude ? (
        <div className="flex flex-wrap items-center gap-2">
          <p className="text-sm text-text-primary">¿Pasar a la siguiente tarea?</p>
          <Button type="button" variant="ghost" size="sm" onClick={() => setConfirmarNoPude(false)}>
            Seguir intentando
          </Button>
          <Button type="button" variant="outline" size="sm" disabled={ocupado} onClick={() => accion('give-up')}>
            Sí, no pude
          </Button>
        </div>
      ) : (
        <div className="flex flex-wrap items-center gap-2">
          <Button type="button" variant="outline" size="sm" disabled={ocupado} onClick={() => accion('help')}>
            {tarea.helps === 0 ? 'Necesito ayuda' : `Necesito ayuda (${tarea.helps})`}
          </Button>
          <Button type="button" variant="ghost" size="sm" onClick={() => setConfirmarNoPude(true)}>
            No pude
          </Button>
        </div>
      )}
    </>
  )
}
