import { useState } from 'react'
import { useQuery } from '@tanstack/react-query'
import { Search, Image } from 'lucide-react'
import { getArtworks, getArtworkCategories } from '@/api/artworks.api'
import { ArtworkCard } from '@/components/artworks/artwork-card'
import { CatalogFilters, type CatalogFilterValues } from '@/components/artworks/catalog-filters'
import { Pager } from '@/components/data'
import { PageShell } from '@/components/layout/page-shell'
import { rememberCategory } from '@/utils/recentCategories'
import { Escalonado } from '@/components/layout/escalonado'

const NO_FILTERS: CatalogFilterValues = { ordering: '-created_at', technique: '', priceMin: '', priceMax: '' }

/** Rango de precio que se manda al servidor, o el error que impide mandarlo. */
function priceRange({ priceMin, priceMax }: CatalogFilterValues): { min?: number; max?: number; error: string | null } {
  const min = priceMin === '' ? undefined : Number(priceMin)
  const max = priceMax === '' ? undefined : Number(priceMax)
  if ((min !== undefined && min < 0) || (max !== undefined && max < 0)) {
    return { error: 'El precio no puede ser negativo.' }
  }
  if (min !== undefined && max !== undefined && min > max) {
    return { error: 'El mínimo no puede ser mayor que el máximo' }
  }
  return { min, max, error: null }
}

export default function ArtworksCatalogPage() {
  const [search, setSearch] = useState('')
  const [categoryId, setCategoryId] = useState<string>('')
  const [page, setPage] = useState(1)
  const [filters, setFilters] = useState<CatalogFilterValues>(NO_FILTERS)
  // Con un rango inválido se sigue mostrando la última búsqueda válida
  const [applied, setApplied] = useState<CatalogFilterValues>(NO_FILTERS)
  const price = priceRange(applied)
  const draftError = priceRange(filters).error

  function changeFilters(next: CatalogFilterValues) {
    setFilters(next)
    if (!priceRange(next).error) {
      setApplied(next)
      setPage(1)
    }
  }

  const { data: categoriesData = [] } = useQuery({
    queryKey: ['artwork-categories'],
    queryFn: () => getArtworkCategories(),
    staleTime: 60 * 60 * 1000,
  })

  const { data: paginatedArtworks, isLoading } = useQuery({
    queryKey: ['artworks', search, categoryId, applied, page],
    queryFn: () =>
      getArtworks({
        search: search || undefined,
        category: categoryId || undefined,
        ordering: applied.ordering,
        technique: applied.technique || undefined,
        price_min: price.min,
        price_max: price.max,
        page,
        page_size: 12,
      }),
    staleTime: 2 * 60 * 1000,
  })

  const artworks = paginatedArtworks?.results ?? []
  const totalCount = paginatedArtworks?.count ?? 0
  const hasNext = Boolean(paginatedArtworks?.next)
  const hasPrev = Boolean(paginatedArtworks?.previous)

  return (
    <div className="min-h-screen pt-16">
      <PageShell
        eyebrow="Artes plásticas"
        accent="magenta"
        title="Catálogo de Obras"
        subtitle="Arte nariñense disponible para adquirir o subastar"
      />

      <main className="mx-auto max-w-6xl px-6 py-8">
        {/* Filtros */}
        <div className="flex flex-col sm:flex-row gap-4 mb-4">
          <div className="relative flex-1">
            <Search size={16} className="absolute left-3 top-1/2 -translate-y-1/2 text-text-muted pointer-events-none" />
            <input
              type="search"
              placeholder="Buscar obras…"
              value={search}
              onChange={(e) => { setSearch(e.target.value); setPage(1) }}
              className="w-full rounded-input border border-border bg-bg-card pl-9 pr-4 py-2.5 font-body text-sm text-text-primary placeholder:text-text-muted focus:outline-none focus:border-azul focus:ring-2 focus:ring-azul/25"
            />
          </div>
          <select
            aria-label="Filtrar por categoría"
            value={categoryId}
            onChange={(e) => { setCategoryId(e.target.value); rememberCategory(e.target.value); setPage(1) }}
            className="rounded-input border border-border bg-bg-card px-3 py-2.5 font-body text-sm text-text-primary focus:outline-none focus:border-azul focus:ring-2 focus:ring-azul/25"
          >
            <option value="">Todas las categorías</option>
            {categoriesData.map((cat) => (
              <option key={cat.id} value={cat.id}>{cat.name}</option>
            ))}
          </select>
        </div>
        <CatalogFilters
          values={filters}
          priceError={draftError}
          onChange={changeFilters}
          onClear={() => changeFilters(NO_FILTERS)}
        />

        {/* Contador */}
        {!isLoading && (
          <p className="font-body text-sm text-text-muted mb-4">
            {totalCount} {totalCount === 1 ? 'obra encontrada' : 'obras encontradas'}
          </p>
        )}

        {/* Grid */}
        {isLoading ? (
          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-5">
            {Array.from({ length: 8 }).map((_, i) => (
              <div key={i} className="rounded-card border border-border bg-bg-card animate-pulse">
                <div className="aspect-[4/3] bg-bg-subtle rounded-t-card" />
                <div className="p-4 space-y-2">
                  <div className="h-4 bg-bg-subtle rounded w-3/4" />
                  <div className="h-3 bg-bg-subtle rounded w-1/2" />
                  <div className="h-5 bg-bg-subtle rounded w-1/3" />
                </div>
              </div>
            ))}
          </div>
        ) : artworks.length === 0 ? (
          <div className="flex flex-col items-center gap-3 py-24 text-text-muted">
            <Image size={40} className="opacity-30" />
            <p className="font-body text-sm">No se encontraron obras con esos filtros.</p>
          </div>
        ) : (
          <Escalonado className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-5">
            {artworks.map((artwork) => <ArtworkCard key={artwork.id} artwork={artwork} />)}
          </Escalonado>
        )}

        {/* Paginación */}
        <Pager page={page} hasPrev={hasPrev} hasNext={hasNext} onChange={setPage} />
      </main>
    </div>
  )
}
