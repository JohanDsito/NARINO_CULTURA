import { cn } from '@/utils'

/**
 * Celdas de encabezado de una tabla, con un solo estilo en toda la web (antes cada tabla tenía el suyo).
 * `compact` es para las tablas dentro de una tarjeta (paneles): sin relleno lateral.
 */
export function TableHeaderCells({ columns, compact = false }: { columns: string[]; compact?: boolean }) {
  return (
    <>
      {columns.map((h) => (
        <th
          key={h}
          className={cn(
            'font-body text-[11px] font-semibold uppercase tracking-wider text-text-secondary',
            compact ? 'pb-2 pr-4' : 'px-4 py-3',
          )}
        >
          {h}
        </th>
      ))}
    </>
  )
}
