import { useState } from 'react'
import { useMutation } from '@tanstack/react-query'
import { toast } from 'sonner'

import { addPilotIncident, deletePilotIncident } from '@/api/pilot.api'
import { FormField } from '@/components/forms'
import { Button } from '@/components/ui/button'
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card'
import { Input } from '@/components/ui/input'
import { Select } from '@/components/ui/select'
import { MODULOS, type IdTarea, type Incidente } from '@/pilot/sesion'
import { getApiErrorMessage } from '@/utils/apiError'

type Nuevo = Omit<Incidente, 'id'>

/** Los incidentes que anota el observador (tarea, módulo, qué pasó y severidad), como en el formato. Van a la base. */
export function PilotIncidents({
  sesion,
  tareas,
  incidentes,
  onCambio,
}: {
  sesion: string
  tareas: IdTarea[]
  incidentes: Incidente[]
  onCambio: () => void
}) {
  const [nuevo, setNuevo] = useState<Nuevo>({ task: tareas[0], module: 'Cuenta', what: '', severity: 1 })
  const anotar = useMutation({
    mutationFn: () => addPilotIncident(sesion, { ...nuevo, what: nuevo.what.trim() }),
    onSuccess: () => {
      setNuevo((n) => ({ ...n, what: '' }))
      onCambio()
    },
    onError: (error) => toast.error(getApiErrorMessage(error)),
  })
  const quitar = useMutation({
    mutationFn: (id: string) => deletePilotIncident(sesion, id),
    onSuccess: onCambio,
    onError: (error) => toast.error(getApiErrorMessage(error)),
  })

  return (
    <Card>
      <CardHeader className="pb-3">
        <CardTitle nivel={2} className="text-lg">Incidentes</CardTitle>
      </CardHeader>
      <CardContent className="flex flex-col gap-3">
        {incidentes.length > 0 && (
          <ul className="flex flex-col gap-2" aria-label="Incidentes anotados">
            {incidentes.map((i) => (
              <li key={i.id} className="flex items-center justify-between gap-2 text-sm">
                <span>
                  {i.task || 'Sin tarea'} · {i.module || 'Sin módulo'} · severidad {i.severity}: {i.what}
                </span>
                <Button type="button" size="sm" variant="ghost" disabled={quitar.isPending} onClick={() => quitar.mutate(i.id)}>
                  Quitar
                </Button>
              </li>
            ))}
          </ul>
        )}
        <div className="grid gap-3 sm:grid-cols-[auto_auto_1fr_auto_auto] sm:items-end">
          <FormField id="inc-tarea" label="Tarea">
            <Select id="inc-tarea" value={nuevo.task} onChange={(e) => setNuevo({ ...nuevo, task: e.target.value as IdTarea | '' })}>
              {tareas.map((t) => (
                <option key={t}>{t}</option>
              ))}
              <option value="">Ninguna</option>
            </Select>
          </FormField>
          <FormField id="inc-modulo" label="Módulo">
            <Select id="inc-modulo" value={nuevo.module} onChange={(e) => setNuevo({ ...nuevo, module: e.target.value })}>
              {MODULOS.map((m) => (
                <option key={m}>{m}</option>
              ))}
            </Select>
          </FormField>
          <FormField id="inc-quepaso" label="Qué pasó">
            <Input id="inc-quepaso" value={nuevo.what} maxLength={500} onChange={(e) => setNuevo({ ...nuevo, what: e.target.value })} />
          </FormField>
          <FormField id="inc-severidad" label="Severidad">
            <Select
              id="inc-severidad"
              value={nuevo.severity}
              onChange={(e) => setNuevo({ ...nuevo, severity: Number(e.target.value) as Incidente['severity'] })}
            >
              <option value={1}>1 leve</option>
              <option value={2}>2 moderada</option>
              <option value={3}>3 grave</option>
            </Select>
          </FormField>
          <Button type="button" disabled={!nuevo.what.trim() || anotar.isPending} onClick={() => anotar.mutate()}>
            Anotar
          </Button>
        </div>
      </CardContent>
    </Card>
  )
}
