import { useState } from 'react'
import { useQuery } from '@tanstack/react-query'
import { Music, Search } from 'lucide-react'

import { getMusicalWorksCatalog } from '@/api/musicians.api'
import { Pager } from '@/components/data'
import { Escalonado } from '@/components/layout/escalonado'
import { ObraMusicalCard } from '@/components/musician/obra-musical-card'

/** Pestaña «Obras musicales» del catálogo: las obras en orden de llegada, la más reciente primero, con buscador. */
export function CatalogoMusical() {
  const [search, setSearch] = useState('')
  const [page, setPage] = useState(1)

  const { data, isLoading } = useQuery({
    queryKey: ['musical-works-catalog', search, page],
    queryFn: () => getMusicalWorksCatalog({ search: search || undefined, page, page_size: 12 }),
    staleTime: 2 * 60 * 1000,
  })

  const obras = data?.results ?? []
  const total = data?.count ?? 0

  return (
    <>
      <div className="relative mb-4">
        <Search size={16} className="absolute left-3 top-1/2 -translate-y-1/2 text-text-muted pointer-events-none" />
        <input
          type="search"
          placeholder="Buscar por título o músico"
          aria-label="Buscar obras musicales"
          value={search}
          onChange={(e) => { setSearch(e.target.value); setPage(1) }}
          className="w-full rounded-input border border-border bg-bg-card pl-9 pr-4 py-2.5 font-body text-sm text-text-primary placeholder:text-text-muted focus:outline-none focus:border-azul focus:ring-2 focus:ring-azul/25"
        />
      </div>

      {!isLoading && (
        <p className="font-body text-sm text-text-muted mb-4">
          {total} {total === 1 ? 'obra musical' : 'obras musicales'}, de la más reciente a la más antigua
        </p>
      )}

      {isLoading ? (
        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-5">
          {Array.from({ length: 6 }).map((_, i) => (
            <div key={i} className="rounded-card border border-border bg-bg-card animate-pulse">
              <div className="aspect-video bg-bg-subtle rounded-t-card" />
              <div className="p-4 space-y-2">
                <div className="h-4 bg-bg-subtle rounded w-3/4" />
                <div className="h-3 bg-bg-subtle rounded w-1/2" />
              </div>
            </div>
          ))}
        </div>
      ) : obras.length === 0 ? (
        <div className="flex flex-col items-center gap-3 py-24 text-text-muted">
          <Music size={40} className="opacity-30" />
          <p className="font-body text-sm">
            {search ? 'No hay obras musicales con esa búsqueda.' : 'Todavía no hay obras musicales.'}
          </p>
        </div>
      ) : (
        <Escalonado className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-5">
          {obras.map((obra) => <ObraMusicalCard key={obra.id} obra={obra} />)}
        </Escalonado>
      )}

      <Pager page={page} hasPrev={Boolean(data?.previous)} hasNext={Boolean(data?.next)} onChange={setPage} />
    </>
  )
}
