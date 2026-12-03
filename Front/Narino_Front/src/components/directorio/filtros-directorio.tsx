import { useId } from 'react'

import { Button } from '@/components/ui/button'
import { Label } from '@/components/ui/label'
import { Select } from '@/components/ui/select'

export interface OpcionFiltro {
  valor: string
  texto: string
}

export interface FiltroDesplegable {
  clave: string
  etiqueta: string
  /** Lo que dice cuando no filtra («Todas», «Todos»). */
  todos: string
  opciones: OpcionFiltro[]
}

/**
 * La barra de filtros de un directorio (V-0034), igual para Artistas y Músicos: los desplegables, un interruptor
 * (respaldo o verificado), el orden, «Limpiar filtros» y cuántos resultados hay. Los valores vienen de la URL.
 */
export function FiltrosDirectorio({
  etiqueta,
  desplegables,
  interruptor,
  orden,
  valores,
  poner,
  limpiar,
  hayFiltros,
  conteo,
}: {
  etiqueta: string
  desplegables: FiltroDesplegable[]
  interruptor: { clave: string; etiqueta: string }
  orden: OpcionFiltro[]
  valores: Record<string, string>
  poner: (clave: string, valor: string) => void
  limpiar: () => void
  hayFiltros: boolean
  conteo: string
}) {
  const id = useId()
  return (
    <section aria-label={etiqueta} className="mb-8 flex flex-col gap-4">
      <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-4">
        {desplegables.map(({ clave, etiqueta: nombre, todos, opciones }) => (
          <div key={clave} className="flex flex-col gap-1.5">
            <Label htmlFor={`${id}-${clave}`}>{nombre}</Label>
            <Select id={`${id}-${clave}`} value={valores[clave]} onChange={(e) => poner(clave, e.target.value)}>
              <option value="">{todos}</option>
              {opciones.map((o) => (
                <option key={o.valor} value={o.valor}>
                  {o.texto}
                </option>
              ))}
            </Select>
          </div>
        ))}
        <div className="flex flex-col gap-1.5">
          <Label htmlFor={`${id}-orden`}>Ordenar por</Label>
          <Select id={`${id}-orden`} value={valores.orden} onChange={(e) => poner('orden', e.target.value)}>
            {orden.map((o) => (
              <option key={o.valor} value={o.valor}>
                {o.texto}
              </option>
            ))}
          </Select>
        </div>
      </div>
      <div className="flex flex-wrap items-center gap-4">
        <label className="inline-flex items-center gap-2 font-body text-sm text-text-primary">
          <input
            type="checkbox"
            checked={valores[interruptor.clave] === 'si'}
            onChange={(e) => poner(interruptor.clave, e.target.checked ? 'si' : '')}
            className="h-4 w-4 rounded border-border text-azul focus:ring-azul"
          />
          {interruptor.etiqueta}
        </label>
        <p aria-live="polite" className="font-body text-sm text-text-secondary">
          {conteo}
        </p>
        {hayFiltros && (
          <Button type="button" variant="ghost" size="sm" onClick={limpiar}>
            Limpiar filtros
          </Button>
        )}
      </div>
    </section>
  )
}
