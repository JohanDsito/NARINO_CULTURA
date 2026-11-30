/**
 * «← Anterior · Página N · Siguiente →» de un listado paginado del backend. No se muestra si hay una sola página.
 * Los botones se apagan cuando no hay página anterior o siguiente.
 */
export function Pager({
  page,
  hasPrev,
  hasNext,
  onChange,
}: {
  page: number
  hasPrev: boolean
  hasNext: boolean
  onChange: (page: number) => void
}) {
  if (!hasPrev && !hasNext) return null
  const button =
    'rounded-btn border border-border px-4 py-2 font-body text-sm text-text-primary hover:bg-bg-card disabled:opacity-40 disabled:cursor-not-allowed transition-colors'
  return (
    <div className="mt-8 flex items-center justify-center gap-4">
      <button type="button" onClick={() => onChange(page - 1)} disabled={!hasPrev} className={button}>
        ← Anterior
      </button>
      <span className="font-body text-sm text-text-muted">Página {page}</span>
      <button type="button" onClick={() => onChange(page + 1)} disabled={!hasNext} className={button}>
        Siguiente →
      </button>
    </div>
  )
}
