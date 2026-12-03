import { useState, type FormEvent } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'

import { getPilotQuestionnaire, sendPilotAnswers } from '@/api/pilot.api'
import { Opciones } from '@/components/pilot/opciones'
import { FormField } from '@/components/forms'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Textarea } from '@/components/ui/textarea'
import { SIN_CONEXION_PILOTO, clavePiloto, usePilotSession } from '@/hooks/usePilot'
import { CLAVE_CUESTIONARIO, mensajeGeneral, paraEnviar, respuestasVacias, type Cuestionario, type Respuestas } from '@/pilot/cuestionario'
import type { SesionParticipante } from '@/pilot/guia'
import { usePilotStore } from '@/store/pilotStore'
import { getApiFieldErrors } from '@/utils/apiError'

import { PaginaPiloto, SinPrueba } from './pilot-comun'

const TITULO = 'Cuestionario de la prueba piloto'
const ESCALA = [1, 2, 3, 4, 5].map((n) => ({ valor: n, texto: String(n) }))

/**
 * El cuestionario del final (#515), con las preguntas y el orden del formato: sobre usted, su forma de trabajar hoy
 * (solo lo de su perfil), el SUS y la utilidad. El puntaje SUS lo calcula el servidor. Se responde una sola vez.
 */
export default function PilotQuestionnairePage() {
  const { codigo, sesion } = usePilotSession()
  const salir = usePilotStore((s) => s.salir)
  if (!codigo) return <SinPrueba />
  if (!sesion) return <PaginaPiloto titulo={TITULO}><p className="text-sm text-text-secondary">Cargando…</p></PaginaPiloto>
  if (sesion.answered) {
    return (
      <PaginaPiloto titulo={TITULO}>
        <p className="text-sm text-text-primary">Sus respuestas quedaron guardadas. ¡Gracias por participar!</p>
        <div>
          <Button type="button" variant="outline" onClick={salir}>
            Salir del modo piloto
          </Button>
        </div>
      </PaginaPiloto>
    )
  }
  if (!sesion.finished_at) {
    return (
      <PaginaPiloto titulo={TITULO}>
        <p className="text-sm text-text-primary">El cuestionario se responde al terminar las tareas. Siga con la que indica la franja de abajo.</p>
      </PaginaPiloto>
    )
  }
  return <Formulario codigo={codigo} sesion={sesion} />
}

function Formulario({ codigo, sesion }: { codigo: string; sesion: SesionParticipante }) {
  const textos = useQuery({ queryKey: CLAVE_CUESTIONARIO, queryFn: getPilotQuestionnaire, staleTime: Infinity })
  if (textos.isError) {
    return (
      <PaginaPiloto titulo={TITULO}>
        <p role="alert" className="text-sm text-error">{SIN_CONEXION_PILOTO}</p>
      </PaginaPiloto>
    )
  }
  if (!textos.data) return <PaginaPiloto titulo={TITULO}><p className="text-sm text-text-secondary">Cargando…</p></PaginaPiloto>
  return <Preguntas codigo={codigo} sesion={sesion} cuestionario={textos.data} />
}

function Preguntas({ codigo, sesion, cuestionario }: { codigo: string; sesion: SesionParticipante; cuestionario: Cuestionario }) {
  const queryClient = useQueryClient()
  const [r, setR] = useState<Respuestas>(respuestasVacias)
  const deSuPerfil = cuestionario.comparison[sesion.profile]
  const enviar = useMutation({
    mutationFn: () => sendPilotAnswers(codigo, paraEnviar(r, deSuPerfil)),
    onSuccess: (nueva) => queryClient.setQueryData(clavePiloto(codigo), nueva),
  })
  const errores = getApiFieldErrors(enviar.error)
  const general = mensajeGeneral(enviar.error, errores)
  const p = cuestionario.questions
  const siTalVezNo = cuestionario.yes_maybe_no.map((v) => ({ valor: v, texto: v }))

  const mandar = (e: FormEvent) => {
    e.preventDefault()
    enviar.mutate()
  }
  const texto = (clave: 'utilPorque' | 'usariaPorque' | 'masUtil' | 'masDificil' | 'comentarios') => (
    <FormField id={clave} label={p[clave]} error={errores[clave]}>
      <Textarea id={clave} rows={3} maxLength={2000} value={r[clave]} onChange={(e) => setR({ ...r, [clave]: e.target.value })} />
    </FormField>
  )

  return (
    <PaginaPiloto titulo={TITULO}>
      <form className="flex flex-col gap-8" onSubmit={mandar} noValidate>
        <section className="flex flex-col gap-4" aria-labelledby="sobre-usted">
          <h2 id="sobre-usted" className="text-lg font-semibold text-text-primary">{p.sobreUsted}</h2>
          <FormField id="municipio" label={p.municipio} error={errores.municipio}>
            <Input id="municipio" value={r.municipio} maxLength={80} onChange={(e) => setR({ ...r, municipio: e.target.value })} />
          </FormField>
          <Opciones
            pregunta={p.usoApps}
            opciones={cuestionario.app_usage.map((v) => ({ valor: v, texto: v }))}
            valor={r.usoApps || null}
            onCambio={(v) => setR({ ...r, usoApps: v })}
            error={errores.usoApps}
            horizontal
          />
        </section>

        <section className="flex flex-col gap-4" aria-labelledby="forma-de-trabajar">
          <h2 id="forma-de-trabajar" className="text-lg font-semibold text-text-primary">{p.formaDeTrabajar}</h2>
          <p className="text-sm text-text-secondary">{p.ayudaMinutos}</p>
          {deSuPerfil.map((clave) => (
            <FormField key={clave} id={clave} label={p[clave]} error={errores[clave]}>
              <Input
                id={clave}
                inputMode="decimal"
                value={r.minutos[clave] ?? ''}
                onChange={(e) => setR({ ...r, minutos: { ...r.minutos, [clave]: e.target.value } })}
              />
            </FormField>
          ))}
        </section>

        <section className="flex flex-col gap-4" aria-labelledby="sus">
          <h2 id="sus" className="text-lg font-semibold text-text-primary">{p.sus}</h2>
          <p className="text-sm text-text-secondary">{p.ayudaSus}</p>
          {cuestionario.sus_items.map((item, n) => (
            <Opciones
              key={item}
              pregunta={`${n + 1}. ${item}`}
              opciones={ESCALA}
              valor={r.sus[n]}
              onCambio={(v) => setR({ ...r, sus: r.sus.map((x, k) => (k === n ? v : x)) })}
              horizontal
            />
          ))}
          {errores.sus && <p className="text-xs text-error">{errores.sus}</p>}
        </section>

        <section className="flex flex-col gap-4" aria-labelledby="utilidad">
          <h2 id="utilidad" className="text-lg font-semibold text-text-primary">{p.utilidad}</h2>
          <Opciones pregunta={p.util} opciones={siTalVezNo} valor={r.util || null} onCambio={(v) => setR({ ...r, util: v })} error={errores.util} horizontal />
          {texto('utilPorque')}
          <Opciones pregunta={p.usaria} opciones={siTalVezNo} valor={r.usaria || null} onCambio={(v) => setR({ ...r, usaria: v })} error={errores.usaria} horizontal />
          {texto('usariaPorque')}
          {texto('masUtil')}
          {texto('masDificil')}
          {texto('comentarios')}
        </section>

        <div className="flex flex-wrap items-center gap-3">
          <Button type="submit" disabled={enviar.isPending}>
            {enviar.isPending ? 'Enviando…' : 'Enviar mis respuestas'}
          </Button>
          {general && (
            <p role="alert" className="text-sm text-error">
              {general}
            </p>
          )}
        </div>
      </form>
    </PaginaPiloto>
  )
}
