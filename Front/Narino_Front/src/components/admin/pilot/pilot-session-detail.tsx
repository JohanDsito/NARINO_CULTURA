import { useEffect, useState } from 'react'
import { useMutation } from '@tanstack/react-query'
import { toast } from 'sonner'

import { deletePilotSession, enviarALaHoja } from '@/api/pilot.api'
import { FormField } from '@/components/forms'
import { Button } from '@/components/ui/button'
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card'
import { Input } from '@/components/ui/input'
import {
  NOMBRE_ESTADO,
  borrarAnotaciones,
  faltaParaEnviar,
  filaDeLaGuia,
  guardarAnotaciones,
  leerAnotaciones,
  resumen,
  segundosDeTarea,
  type Anotaciones,
  type SesionGuiada,
} from '@/pilot/guia'
import { formatoReloj } from '@/pilot/sesion'
import { getApiErrorMessage } from '@/utils/apiError'

import { PilotIncidents } from './pilot-incidents'

const CONFIG_URL = 'piloto.urlHoja'
const CONFIG_CLAVE = 'piloto.claveHoja'

function leerConfig(clave: string) {
  try {
    return localStorage.getItem(clave) ?? ''
  } catch {
    return ''
  }
}

function guardarConfig(clave: string, valor: string) {
  try {
    localStorage.setItem(clave, valor)
  } catch {
    // Sin almacenamiento hay que volver a escribirla la próxima vez
  }
}

/**
 * Una sesión guiada en vivo: la plataforma mide los tiempos, las ayudas, los errores y el resultado de cada tarea; el
 * observador agrega notas e incidentes y, al terminar, envía la fila a la hoja de Google.
 */
export function PilotSessionDetail({ sesion, recibida, onBorrada }: { sesion: SesionGuiada; recibida: number; onBorrada: () => void }) {
  const [anotaciones, setAnotaciones] = useState<Anotaciones>(() => leerAnotaciones(sesion.id))
  const [ahora, setAhora] = useState(() => Date.now())
  const [url, setUrl] = useState(() => leerConfig(CONFIG_URL))
  const [clave, setClave] = useState(() => leerConfig(CONFIG_CLAVE))

  useEffect(() => guardarAnotaciones(sesion.id, anotaciones), [sesion.id, anotaciones])
  useEffect(() => {
    const reloj = window.setInterval(() => setAhora(Date.now()), 1000)
    return () => window.clearInterval(reloj)
  }, [])

  const enviar = useMutation({
    mutationFn: () => enviarALaHoja(url.trim(), clave.trim(), filaDeLaGuia(sesion, anotaciones)),
    onSuccess: () => toast.success(`Enviamos la sesión ${sesion.code} a la hoja.`),
    onError: (error) => toast.error(error instanceof Error ? error.message : 'No se pudo enviar.'),
  })

  const borrar = useMutation({
    mutationFn: () => deletePilotSession(sesion.id),
    onSuccess: () => {
      borrarAnotaciones(sesion.id)
      toast.success(`Borramos la sesión ${sesion.code}.`)
      onBorrada()
    },
    onError: (error) => toast.error(getApiErrorMessage(error)),
  })

  const falta = faltaParaEnviar(sesion)
  const configurada = Boolean(url.trim() && clave.trim())

  const descargar = () => {
    const blob = new Blob([JSON.stringify(filaDeLaGuia(sesion, anotaciones), null, 2)], { type: 'application/json' })
    const enlace = document.createElement('a')
    enlace.href = URL.createObjectURL(blob)
    enlace.download = `piloto-${sesion.code}.json`
    enlace.click()
    URL.revokeObjectURL(enlace.href)
  }

  const confirmarBorrado = () => {
    if (window.confirm(`¿Borrar la sesión ${sesion.code}? Se pierden sus tiempos y sus notas.`)) borrar.mutate()
  }

  return (
    <div className="flex flex-col gap-5">
      <Card className="p-0 md:p-0">
        <CardHeader className="pb-3">
          <CardTitle nivel={2} className="text-lg">
            Sesión {sesion.code} · {sesion.profile} · {sesion.client}
          </CardTitle>
        </CardHeader>
        <CardContent className="flex flex-col gap-2">
          <p className="text-sm text-text-secondary">Código de ingreso</p>
          <p className="font-mono text-3xl font-semibold tracking-widest text-text-primary" aria-label="Código de ingreso">
            {sesion.join_code}
          </p>
          <p className="text-sm text-text-secondary">
            Díctaselo al participante: entra con «Vengo a la prueba piloto», en el inicio de sesión. Sirve por 12 horas.
          </p>
          <p className="text-sm text-text-primary">
            {resumen(sesion)}
            {sesion.observer && ` · Observa ${sesion.observer}`}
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
              <Input
                aria-label={`Qué pasó en ${t.id}`}
                placeholder="Qué pasó o frase del participante"
                value={anotaciones.notas[t.id] ?? ''}
                onChange={(e) => setAnotaciones((a) => ({ ...a, notas: { ...a.notas, [t.id]: e.target.value } }))}
              />
            </li>
          )
        })}
      </ul>

      <PilotIncidents
        tareas={sesion.tasks.map((t) => t.id)}
        incidentes={anotaciones.incidentes}
        onCambio={(incidentes) => setAnotaciones((a) => ({ ...a, incidentes }))}
      />

      <Card className="p-0 md:p-0">
        <CardHeader className="pb-3">
          <CardTitle nivel={2} className="text-lg">Cerrar la sesión</CardTitle>
        </CardHeader>
        <CardContent className="flex flex-col gap-4">
          <div className="flex flex-wrap gap-3">
            <Button type="button" disabled={falta.length > 0 || !configurada || enviar.isPending} onClick={() => enviar.mutate()}>
              {enviar.isPending ? 'Enviando…' : 'Enviar a la hoja'}
            </Button>
            <Button type="button" variant="ghost" onClick={descargar}>
              Descargar la sesión (JSON)
            </Button>
            <Button type="button" variant="outline" disabled={borrar.isPending} onClick={confirmarBorrado}>
              Borrar la sesión
            </Button>
          </div>
          {falta.length > 0 && (
            <ul className="list-disc pl-5 text-sm text-text-secondary" aria-label="Lo que falta">
              {falta.map((f) => (
                <li key={f}>{f}</li>
              ))}
            </ul>
          )}
          <details className="text-sm">
            <summary className="cursor-pointer text-text-secondary">Conexión con la hoja de Google</summary>
            <div className="mt-3 grid gap-3 sm:grid-cols-2">
              <FormField id="url-hoja" label="URL de la aplicación web (Apps Script)">
                <Input
                  id="url-hoja"
                  value={url}
                  onChange={(e) => {
                    setUrl(e.target.value)
                    guardarConfig(CONFIG_URL, e.target.value)
                  }}
                />
              </FormField>
              <FormField id="clave-hoja" label="Clave de envío">
                <Input
                  id="clave-hoja"
                  type="password"
                  value={clave}
                  onChange={(e) => {
                    setClave(e.target.value)
                    guardarConfig(CONFIG_CLAVE, e.target.value)
                  }}
                />
              </FormField>
            </div>
          </details>
        </CardContent>
      </Card>
    </div>
  )
}
