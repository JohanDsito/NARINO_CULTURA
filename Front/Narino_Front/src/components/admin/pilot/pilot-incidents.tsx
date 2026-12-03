import { useState } from 'react'

import { FormField } from '@/components/forms'
import { Button } from '@/components/ui/button'
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card'
import { Input } from '@/components/ui/input'
import { Select } from '@/components/ui/select'
import { MODULOS, type IdTarea, type Incidente } from '@/pilot/sesion'

/** Los incidentes que anota el observador (tarea, módulo, qué pasó y severidad), como en el formato del piloto. */
export function PilotIncidents({
  tareas,
  incidentes,
  onCambio,
}: {
  tareas: IdTarea[]
  incidentes: Incidente[]
  onCambio: (incidentes: Incidente[]) => void
}) {
  const [nuevo, setNuevo] = useState<Incidente>({ tarea: tareas[0], modulo: 'Cuenta', quepaso: '', severidad: 1 })

  return (
    <Card className="p-0 md:p-0">
      <CardHeader className="pb-3">
        <CardTitle nivel={2} className="text-lg">Incidentes</CardTitle>
      </CardHeader>
      <CardContent className="flex flex-col gap-3">
        {incidentes.length > 0 && (
          <ul className="flex flex-col gap-2" aria-label="Incidentes anotados">
            {incidentes.map((i, n) => (
              <li key={n} className="flex items-center justify-between gap-2 text-sm">
                <span>
                  {i.tarea} · {i.modulo} · severidad {i.severidad}: {i.quepaso}
                </span>
                <Button type="button" size="sm" variant="ghost" onClick={() => onCambio(incidentes.filter((_, k) => k !== n))}>
                  Quitar
                </Button>
              </li>
            ))}
          </ul>
        )}
        <div className="grid gap-3 sm:grid-cols-[auto_auto_1fr_auto_auto] sm:items-end">
          <FormField id="inc-tarea" label="Tarea">
            <Select id="inc-tarea" value={nuevo.tarea} onChange={(e) => setNuevo({ ...nuevo, tarea: e.target.value as IdTarea })}>
              {tareas.map((t) => (
                <option key={t}>{t}</option>
              ))}
            </Select>
          </FormField>
          <FormField id="inc-modulo" label="Módulo">
            <Select id="inc-modulo" value={nuevo.modulo} onChange={(e) => setNuevo({ ...nuevo, modulo: e.target.value as Incidente['modulo'] })}>
              {MODULOS.map((m) => (
                <option key={m}>{m}</option>
              ))}
            </Select>
          </FormField>
          <FormField id="inc-quepaso" label="Qué pasó">
            <Input id="inc-quepaso" value={nuevo.quepaso} onChange={(e) => setNuevo({ ...nuevo, quepaso: e.target.value })} />
          </FormField>
          <FormField id="inc-severidad" label="Severidad">
            <Select
              id="inc-severidad"
              value={nuevo.severidad}
              onChange={(e) => setNuevo({ ...nuevo, severidad: Number(e.target.value) as Incidente['severidad'] })}
            >
              <option value={1}>1 leve</option>
              <option value={2}>2 moderada</option>
              <option value={3}>3 grave</option>
            </Select>
          </FormField>
          <Button
            type="button"
            disabled={!nuevo.quepaso.trim()}
            onClick={() => {
              onCambio([...incidentes, nuevo])
              setNuevo({ ...nuevo, quepaso: '' })
            }}
          >
            Anotar
          </Button>
        </div>
      </CardContent>
    </Card>
  )
}
