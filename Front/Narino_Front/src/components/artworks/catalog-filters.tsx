import { ARTWORK_ORDERINGS, ARTWORK_TECHNIQUES } from '@/constants/labels'

export interface CatalogFilterValues {
  ordering: string
  technique: string
  /** Texto del campo; vacío si no se filtra por precio. */
  priceMin: string
  priceMax: string
}

const fieldClass =
  'rounded-input border border-border bg-bg-card px-3 py-2.5 font-body text-sm text-text-primary focus:outline-none focus:border-azul focus:ring-2 focus:ring-azul/25'

/** Filtros extra del catálogo, como en la app: orden, técnica y rango de precio. */
export function CatalogFilters({
  values,
  priceError,
  onChange,
  onClear,
}: {
  values: CatalogFilterValues
  priceError: string | null
  onChange: (values: CatalogFilterValues) => void
  onClear: () => void
}) {
  const set = (patch: Partial<CatalogFilterValues>) => onChange({ ...values, ...patch })
  const active = values.technique !== '' || values.priceMin !== '' || values.priceMax !== '' || values.ordering !== '-created_at'

  return (
    <div className="mb-8 space-y-2">
      <div className="flex flex-wrap items-end gap-3">
        <label className="flex flex-col gap-1 font-body text-[12px] font-medium text-text-muted">
          Ordenar por
          <select className={fieldClass} value={values.ordering} onChange={(e) => set({ ordering: e.target.value })}>
            {ARTWORK_ORDERINGS.map((o) => (
              <option key={o.value} value={o.value}>
                {o.label}
              </option>
            ))}
          </select>
        </label>
        <label className="flex flex-col gap-1 font-body text-[12px] font-medium text-text-muted">
          Técnica
          <select className={fieldClass} value={values.technique} onChange={(e) => set({ technique: e.target.value })}>
            <option value="">Cualquier técnica</option>
            {ARTWORK_TECHNIQUES.map((t) => (
              <option key={t} value={t}>
                {t}
              </option>
            ))}
          </select>
        </label>
        <fieldset className="flex items-end gap-2">
          <legend className="mb-1 font-body text-[12px] font-medium text-text-muted">Precio (COP)</legend>
          <input
            type="number"
            inputMode="numeric"
            min={0}
            aria-label="Precio mínimo"
            placeholder="Mínimo"
            value={values.priceMin}
            onChange={(e) => set({ priceMin: e.target.value })}
            className={`${fieldClass} w-32`}
          />
          <span className="pb-2.5 text-text-muted" aria-hidden>
            —
          </span>
          <input
            type="number"
            inputMode="numeric"
            min={0}
            aria-label="Precio máximo"
            placeholder="Máximo"
            value={values.priceMax}
            onChange={(e) => set({ priceMax: e.target.value })}
            className={`${fieldClass} w-32`}
          />
        </fieldset>
        {active && (
          <button
            type="button"
            onClick={onClear}
            className="pb-2.5 font-body text-sm font-semibold text-azul hover:underline"
          >
            Limpiar filtros
          </button>
        )}
      </div>
      {priceError && (
        <p role="alert" className="font-body text-sm text-error">
          {priceError}
        </p>
      )}
    </div>
  )
}
