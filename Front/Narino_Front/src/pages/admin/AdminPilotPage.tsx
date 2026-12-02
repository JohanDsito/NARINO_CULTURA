import { useEffect, useState } from 'react'
import { useMutation } from '@tanstack/react-query'
import { CheckCircle2, Circle, Play, Square } from 'lucide-react'
import { toast } from 'sonner'

import { enviarALaHoja, getPilotEvidence, type EvidenciaPiloto } from '@/api/pilot.api'
import { FormField } from '@/components/forms'
import { PageShell } from '@/components/layout/page-shell'
import { Button } from '@/components/ui/button'
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card'
import { Input } from '@/components/ui/input'
import { Select } from '@/components/ui/select'
import {
  MODULOS,
  TAREAS,
  borrar,
  cambiarPerfil,
  faltantes,
  formatoReloj,
  guardar,
  paraLaHoja,
  recuperar,
  segundos,
  sesionNueva,
  type Cliente,
  type DefTarea,
  type Incidente,
  type Perfil,
  type RegistroTarea,
  type Resultado,
  type Sesion,
} from '@/pilot/sesion'
import { getApiErrorMessage } from '@/utils/apiError'

const CONFIG_URL = 'piloto.urlHoja'
const CONFIG_CLAVE = 'piloto.claveHoja'

function Contador({ valor, etiqueta, onCambio }: { valor: number; etiqueta: string; onCambio: (v: number) => void }) {
  return (
    <div className="flex items-center gap-1" role="group" aria-label={etiqueta}>
      <Button type="button" size="sm" variant="outline" aria-label={`Restar ${etiqueta.toLowerCase()}`} disabled={valor === 0} onClick={() => onCambio(valor - 1)}>
        −
      </Button>
      <span className="w-6 text-center tabular-nums" aria-live="polite">
        {valor}
      </span>
      <Button type="button" size="sm" variant="outline" aria-label={`Sumar ${etiqueta.toLowerCase()}`} onClick={() => onCambio(valor + 1)}>
        +
      </Button>
    </div>
  )
}

function FilaTarea({
  def,
  registro,
  ahora,
  verificacion,
  onCambio,
}: {
  def: DefTarea
  registro: RegistroTarea
  ahora: number
  verificacion?: { ok: boolean; detail: string }
  onCambio: (r: RegistroTarea) => void
}) {
  const corriendo = registro.inicio !== null && registro.fin === null
  const transcurrido = segundos(registro, ahora)
  const excedido = transcurrido !== null && transcurrido > def.maximo
  const cambiar = (parcial: Partial<RegistroTarea>) => onCambio({ ...registro, ...parcial })

  return (
    <li className="flex flex-col gap-3 rounded-card border border-border bg-bg-card p-4" aria-label={`${def.id}: ${def.nombre}`}>
      <div className="flex flex-wrap items-center justify-between gap-2">
        <p className="font-medium text-text-primary">
          {def.id} · {def.nombre} <span className="text-sm font-normal text-text-secondary">(máx. {def.maximo / 60} min)</span>
        </p>
        <label className="flex items-center gap-2 text-sm text-text-secondary">
          <input type="checkbox" checked={registro.aplica} onChange={(e) => cambiar({ aplica: e.target.checked })} />
          Aplica a su perfil
        </label>
      </div>
      {registro.aplica && (
        <>
          <div className="flex flex-wrap items-center gap-3">
            <span className={`text-2xl font-semibold tabular-nums ${excedido ? 'text-error' : 'text-text-primary'}`} aria-label={`Tiempo de ${def.id}`}>
              {formatoReloj(transcurrido)}
            </span>
            {corriendo ? (
              <Button type="button" size="sm" onClick={() => cambiar({ fin: Date.now() })} className="gap-1">
                <Square size={14} aria-hidden /> Terminar {def.id}
              </Button>
            ) : (
              <Button type="button" size="sm" variant="outline" onClick={() => cambiar({ inicio: Date.now(), fin: null })} className="gap-1">
                <Play size={14} aria-hidden /> {registro.inicio === null ? `Iniciar ${def.id}` : `Repetir ${def.id}`}
              </Button>
            )}
            {excedido && <span className="text-sm text-error">Pasó el tiempo máximo: márcala N.</span>}
          </div>
          <div className="flex flex-wrap items-center gap-4">
            <div role="radiogroup" aria-label={`Resultado de ${def.id}`} className="flex gap-1">
              {(['S', 'A', 'N'] as Resultado[]).map((r) => (
                <Button
                  key={r}
                  type="button"
                  size="sm"
                  role="radio"
                  aria-checked={registro.resultado === r}
                  variant={registro.resultado === r ? 'primary' : 'outline'}
                  onClick={() => cambiar({ resultado: r })}
                >
                  {r}
                </Button>
              ))}
            </div>
            <span className="text-sm text-text-secondary">Errores</span>
            <Contador etiqueta={`Errores en ${def.id}`} valor={registro.errores} onCambio={(errores) => cambiar({ errores })} />
            <span className="text-sm text-text-secondary">Ayudas</span>
            <Contador etiqueta={`Ayudas en ${def.id}`} valor={registro.ayudas} onCambio={(ayudas) => cambiar({ ayudas })} />
            {/* Protocolo, sección 7: con más de dos ayudas la tarea es N */}
            {registro.ayudas > 2 && registro.resultado !== 'N' && <span className="text-sm text-error">Más de dos ayudas: márcala N.</span>}
          </div>
          <Input aria-label={`Qué pasó en ${def.id}`} placeholder="Qué pasó o frase del participante" value={registro.nota} onChange={(e) => cambiar({ nota: e.target.value })} />
          {verificacion && (
            <p className={`flex items-center gap-2 text-sm ${verificacion.ok ? 'text-selva' : 'text-text-secondary'}`}>
              {verificacion.ok ? <CheckCircle2 size={16} aria-hidden /> : <Circle size={16} aria-hidden />}
              {verificacion.ok ? 'La plataforma lo confirma: ' : 'La plataforma aún no lo registra: '}
              {verificacion.detail}
            </p>
          )}
        </>
      )}
    </li>
  )
}

/**
 * Consola de monitoreo de la prueba piloto (Apéndice C): el observador cronometra cada tarea, anota el resultado, los
 * errores, las ayudas y los incidentes, y la plataforma confirma el criterio de éxito de cada tarea. Al terminar, la
 * sesión va a la hoja de Google del equipo, que arma el formato del participante con la encuesta.
 */
export default function AdminPilotPage() {
  const [sesion, setSesion] = useState<Sesion>(recuperar)
  const [ahora, setAhora] = useState(() => Date.now())
  const [evidencia, setEvidencia] = useState<EvidenciaPiloto | null>(null)
  const [url, setUrl] = useState(() => localStorage.getItem(CONFIG_URL) ?? '')
  const [clave, setClave] = useState(() => localStorage.getItem(CONFIG_CLAVE) ?? '')
  const [incidente, setIncidente] = useState<Incidente>({ tarea: 'T1', modulo: 'Cuenta', quepaso: '', severidad: 1 })

  useEffect(() => guardar(sesion), [sesion])
  useEffect(() => {
    const reloj = window.setInterval(() => setAhora(Date.now()), 500)
    return () => window.clearInterval(reloj)
  }, [])

  const actualizar = (cambio: Partial<Sesion>) => setSesion((s) => ({ ...s, ...cambio }))

  const verificar = useMutation({
    mutationFn: () => getPilotEvidence(sesion.correo.trim(), sesion.inicio),
    onSuccess: (datos) => {
      setEvidencia(datos)
      if (!datos.found) toast.error('No hay una cuenta con ese correo.')
    },
    onError: (error) => toast.error(getApiErrorMessage(error)),
  })

  const enviar = useMutation({
    mutationFn: () => enviarALaHoja(url.trim(), clave.trim(), paraLaHoja(sesion, evidencia?.tasks, new Date().toISOString())),
    onSuccess: () => toast.success(`Enviamos la sesión ${sesion.codigo} a la hoja.`),
    onError: (error) => toast.error(error instanceof Error ? error.message : 'No se pudo enviar.'),
  })

  const falta = faltantes(sesion)
  const configurada = Boolean(url.trim() && clave.trim())

  const descargar = () => {
    const blob = new Blob([JSON.stringify(paraLaHoja(sesion, evidencia?.tasks), null, 2)], { type: 'application/json' })
    const enlace = document.createElement('a')
    enlace.href = URL.createObjectURL(blob)
    enlace.download = `piloto-${sesion.codigo || 'sin-codigo'}.json`
    enlace.click()
    URL.revokeObjectURL(enlace.href)
  }

  const nueva = () => {
    if (!window.confirm('¿Empezar una sesión nueva? Lo que no hayas enviado se pierde.')) return
    borrar()
    setEvidencia(null)
    setSesion(sesionNueva())
  }

  return (
    <div className="min-h-screen pt-16">
      <PageShell title="Monitoreo del piloto" subtitle="Cronómetro, resultados e incidentes de cada participante, confirmados con la plataforma" />
      <div className="mx-auto flex max-w-5xl flex-col gap-5 px-6 py-8">
        <Card>
          <CardHeader className="pb-3">
            <CardTitle nivel={2} className="text-lg">Participante</CardTitle>
          </CardHeader>
          <CardContent className="grid gap-4 sm:grid-cols-2">
            <FormField id="codigo" label="Código (P01, P02…)">
              <Input id="codigo" value={sesion.codigo} maxLength={3} onChange={(e) => actualizar({ codigo: e.target.value.toUpperCase() })} />
            </FormField>
            <FormField id="observador" label="Observador">
              <Input id="observador" value={sesion.observador} onChange={(e) => actualizar({ observador: e.target.value })} />
            </FormField>
            <FormField id="correo" label="Correo de la cuenta que usa en la sesión" hint="Solo para que la plataforma confirme cada tarea.">
              <Input id="correo" type="email" value={sesion.correo} onChange={(e) => actualizar({ correo: e.target.value })} />
            </FormField>
            <FormField id="perfil" label="Perfil">
              <Select id="perfil" value={sesion.perfil} onChange={(e) => setSesion((s) => cambiarPerfil(s, e.target.value as Perfil))}>
                {(['Creador', 'Comprador', 'Gestor', 'Más de uno'] as Perfil[]).map((p) => (
                  <option key={p}>{p}</option>
                ))}
              </Select>
            </FormField>
            <FormField id="cliente" label="Cliente usado">
              <Select id="cliente" value={sesion.cliente} onChange={(e) => actualizar({ cliente: e.target.value as Cliente })}>
                <option>App Android</option>
                <option>Web</option>
              </Select>
            </FormField>
            <div className="flex flex-wrap items-center gap-3 sm:col-span-2">
              {sesion.inicio ? (
                <p className="text-sm text-text-secondary">Sesión iniciada a las {new Date(sesion.inicio).toLocaleTimeString('es-CO')}.</p>
              ) : (
                <Button type="button" onClick={() => actualizar({ inicio: new Date().toISOString() })}>
                  Iniciar la sesión
                </Button>
              )}
              <Button type="button" variant="outline" onClick={nueva}>
                Nueva sesión
              </Button>
            </div>
          </CardContent>
        </Card>

        <ul className="flex flex-col gap-3" aria-label="Tareas">
          {TAREAS.map((def) => (
            <FilaTarea
              key={def.id}
              def={def}
              registro={sesion.tareas[def.id]}
              ahora={ahora}
              verificacion={evidencia?.found ? evidencia.tasks[def.id] : undefined}
              onCambio={(r) => setSesion((s) => ({ ...s, tareas: { ...s.tareas, [def.id]: r } }))}
            />
          ))}
        </ul>

        <Card>
          <CardHeader className="pb-3">
            <CardTitle nivel={2} className="text-lg">Incidentes</CardTitle>
          </CardHeader>
          <CardContent className="flex flex-col gap-3">
            {sesion.incidentes.length > 0 && (
              <ul className="flex flex-col gap-2" aria-label="Incidentes anotados">
                {sesion.incidentes.map((i, n) => (
                  <li key={n} className="flex items-center justify-between gap-2 text-sm">
                    <span>
                      {i.tarea} · {i.modulo} · severidad {i.severidad}: {i.quepaso}
                    </span>
                    <Button type="button" size="sm" variant="ghost" onClick={() => actualizar({ incidentes: sesion.incidentes.filter((_, k) => k !== n) })}>
                      Quitar
                    </Button>
                  </li>
                ))}
              </ul>
            )}
            <div className="grid gap-3 sm:grid-cols-[auto_auto_1fr_auto_auto] sm:items-end">
              <FormField id="inc-tarea" label="Tarea">
                <Select id="inc-tarea" value={incidente.tarea} onChange={(e) => setIncidente({ ...incidente, tarea: e.target.value as Incidente['tarea'] })}>
                  {TAREAS.map((t) => (
                    <option key={t.id}>{t.id}</option>
                  ))}
                </Select>
              </FormField>
              <FormField id="inc-modulo" label="Módulo">
                <Select id="inc-modulo" value={incidente.modulo} onChange={(e) => setIncidente({ ...incidente, modulo: e.target.value as Incidente['modulo'] })}>
                  {MODULOS.map((m) => (
                    <option key={m}>{m}</option>
                  ))}
                </Select>
              </FormField>
              <FormField id="inc-quepaso" label="Qué pasó">
                <Input id="inc-quepaso" value={incidente.quepaso} onChange={(e) => setIncidente({ ...incidente, quepaso: e.target.value })} />
              </FormField>
              <FormField id="inc-severidad" label="Severidad">
                <Select id="inc-severidad" value={incidente.severidad} onChange={(e) => setIncidente({ ...incidente, severidad: Number(e.target.value) as Incidente['severidad'] })}>
                  <option value={1}>1 leve</option>
                  <option value={2}>2 moderada</option>
                  <option value={3}>3 grave</option>
                </Select>
              </FormField>
              <Button
                type="button"
                disabled={!incidente.quepaso.trim()}
                onClick={() => {
                  actualizar({ incidentes: [...sesion.incidentes, incidente] })
                  setIncidente({ ...incidente, quepaso: '' })
                }}
              >
                Anotar
              </Button>
            </div>
          </CardContent>
        </Card>

        <Card>
          <CardHeader className="pb-3">
            <CardTitle nivel={2} className="text-lg">Cerrar la sesión</CardTitle>
          </CardHeader>
          <CardContent className="flex flex-col gap-4">
            <div className="flex flex-wrap gap-3">
              <Button type="button" variant="outline" disabled={!sesion.correo.trim() || verificar.isPending} onClick={() => verificar.mutate()}>
                {verificar.isPending ? 'Verificando…' : 'Verificar en la plataforma'}
              </Button>
              <Button type="button" disabled={falta.length > 0 || !configurada || enviar.isPending} onClick={() => enviar.mutate()}>
                {enviar.isPending ? 'Enviando…' : 'Enviar a la hoja'}
              </Button>
              <Button type="button" variant="ghost" onClick={descargar}>
                Descargar la sesión (JSON)
              </Button>
            </div>
            {falta.length > 0 && (
              <div className="text-sm text-text-secondary">
                <p>Antes de enviar falta:</p>
                <ul className="list-disc pl-5" aria-label="Lo que falta">
                  {falta.map((f) => (
                    <li key={f}>{f}</li>
                  ))}
                </ul>
              </div>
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
                      localStorage.setItem(CONFIG_URL, e.target.value)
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
                      localStorage.setItem(CONFIG_CLAVE, e.target.value)
                    }}
                  />
                </FormField>
              </div>
            </details>
          </CardContent>
        </Card>
      </div>
    </div>
  )
}
