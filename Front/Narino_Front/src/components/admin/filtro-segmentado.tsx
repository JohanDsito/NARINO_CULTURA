import { cn } from '@/utils'

export interface OpcionFiltro<T extends string> {
  valor: T
  etiqueta: string
  /** Cuántos hay en esa opción, si se sabe: se muestra como un contador al lado. */
  cuenta?: number
}

/**
 * Fila de opciones excluyentes (estado de una lista, pestaña de una sección). En el celular se desliza de lado en
 * vez de partirse en dos renglones; cada opción es un botón con aria-pressed.
 */
export function FiltroSegmentado<T extends string>({
  etiqueta,
  opciones,
  valor,
  onChange,
  className,
}: {
  /** Nombre del grupo para los lectores de pantalla («Estado», «Sección»). */
  etiqueta: string
  opciones: readonly OpcionFiltro<T>[]
  valor: T
  onChange: (valor: T) => void
  className?: string
}) {
  return (
    <div
      role="group"
      aria-label={etiqueta}
      className={cn('-mx-1 flex gap-1.5 overflow-x-auto px-1 pb-1 [scrollbar-width:none]', className)}
    >
      {opciones.map((opcion) => {
        const activa = opcion.valor === valor
        return (
          <button
            key={opcion.valor}
            type="button"
            aria-pressed={activa}
            onClick={() => onChange(opcion.valor)}
            className={cn(
              'inline-flex h-9 flex-none items-center gap-2 whitespace-nowrap rounded-full border-[1.5px] px-3.5 text-[13px] font-semibold transition-colors focus-visible:outline-2',
              activa
                ? 'border-azul-fill bg-azul-fill text-on-azul'
                : 'border-border text-text-primary hover:border-azul/60 hover:bg-azul-tint',
            )}
          >
            {opcion.etiqueta}
            {opcion.cuenta !== undefined && (
              <span
                className={cn(
                  'flex h-5 min-w-5 items-center justify-center rounded-full px-1.5 text-[11px] font-bold',
                  activa ? 'bg-white/25 text-on-azul' : 'bg-bg-subtle text-text-secondary',
                )}
              >
                {opcion.cuenta}
              </span>
            )}
          </button>
        )
      })}
    </div>
  )
}
