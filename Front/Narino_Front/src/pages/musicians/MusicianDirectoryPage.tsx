import { useState } from 'react'
import { useQuery } from '@tanstack/react-query'
import { Link } from 'react-router-dom'
import { Search, Music } from 'lucide-react'
import { FaSpotify, FaYoutube } from 'react-icons/fa'
import { getMusicGenres, getMusicianFilterOptions, listMusicians } from '@/api/musicians.api'
import { FiltrosDirectorio } from '@/components/directorio/filtros-directorio'
import { useFiltrosUrl } from '@/hooks/useFiltrosUrl'
import { Card } from '@/components/ui/card'
import { Badge } from '@/components/ui/badge'
import { PageShell } from '@/components/layout/page-shell'
import { ROUTES } from '@/constants/routes'
import { AGGREGATION_TYPE_LABELS } from '@/constants/labels'
import type { AggregationType } from '@/types'
import { Escalonado } from '@/components/layout/escalonado'
import { PestanasSeccion } from '@/components/layout/pestanas-seccion'
import { PESTANAS_ARTISTAS } from '@/constants/secciones'

/** Tipos de agrupación para el filtro (sin «Todos», que pone la barra de filtros). */
const TIPOS = [
  { valor: 'SOLISTA', texto: 'Solistas' },
  { valor: 'BANDA', texto: 'Bandas' },
  { valor: 'DJ', texto: 'DJs' },
  { valor: 'COLECTIVO', texto: 'Colectivos' },
  { valor: 'DUO', texto: 'Dúos' },
  { valor: 'TRIO', texto: 'Tríos' },
]

/** Filtros del directorio en la URL (V-0034), los mismos de Artistas. */
const FILTROS = ['genero', 'ciudad', 'tipo', 'verificado', 'orden'] as const

const ORDEN_MUSICOS = [
  { valor: '', texto: 'Más populares' },
  { valor: '-followers_count', texto: 'Más seguidos' },
  { valor: '-created_at', texto: 'Más recientes' },
]

export default function MusicianDirectoryPage() {
  const [search, setSearch] = useState('')
  const filtros = useFiltrosUrl(FILTROS)
  const { genero, ciudad, tipo, verificado, orden } = filtros.valores

  const { data: generos = [] } = useQuery({ queryKey: ['musician-genres'], queryFn: getMusicGenres, staleTime: 10 * 60 * 1000 })
  const { data: opcionesFiltro } = useQuery({
    queryKey: ['musicians', 'filter-options'],
    queryFn: getMusicianFilterOptions,
    staleTime: 10 * 60 * 1000,
  })

  const { data, isLoading } = useQuery({
    queryKey: ['musicians', search, genero, ciudad, tipo, verificado, orden],
    queryFn: () =>
      listMusicians({
        search: search || undefined,
        genre: genero || undefined,
        city: ciudad || undefined,
        aggregation_type: (tipo || undefined) as AggregationType | undefined,
        is_verified: verificado === 'si' ? true : undefined,
        ordering: orden || undefined,
        page_size: 18,
      }),
    staleTime: 2 * 60 * 1000,
  })

  const musicians = data?.results ?? []

  return (
    <div className="min-h-screen pt-16">
      <PestanasSeccion etiqueta="Artistas y músicos" pestanas={PESTANAS_ARTISTAS} />
      <PageShell
        eyebrow="Música"
        accent="azul"
        title="Músicos de Nariño"
        subtitle="Artistas sonoros del departamento — solos, bandas, colectivos y más"
      />

      <div className="mx-auto max-w-6xl px-6 py-8">
        {/* Filtros */}
        <div className="flex flex-col sm:flex-row gap-4 mb-8">
          <div className="relative flex-1">
            <Search size={16} className="absolute left-3 top-1/2 -translate-y-1/2 text-text-muted pointer-events-none" />
            <input
              type="search"
              placeholder="Buscar músicos"
              aria-label="Buscar músicos"
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              className="w-full rounded-input border border-border bg-bg-card pl-9 pr-4 py-2.5 font-body text-sm text-text-primary placeholder:text-text-muted focus:outline-none focus:ring-2 focus:ring-azul/50"
            />
          </div>
        </div>

        <FiltrosDirectorio
          etiqueta="Filtros de músicos"
          desplegables={[
            { clave: 'genero', etiqueta: 'Género', todos: 'Todos', opciones: generos.map((g) => ({ valor: g.slug, texto: g.name })) },
            {
              clave: 'ciudad',
              etiqueta: 'Ciudad',
              todos: 'Todas',
              opciones: (opcionesFiltro?.cities ?? []).map((c) => ({ valor: c, texto: c })),
            },
            { clave: 'tipo', etiqueta: 'Tipo de agrupación', todos: 'Todos', opciones: TIPOS },
          ]}
          interruptor={{ clave: 'verificado', etiqueta: 'Solo verificados' }}
          orden={ORDEN_MUSICOS}
          valores={filtros.valores}
          poner={(clave, valor) => filtros.poner(clave as (typeof FILTROS)[number], valor)}
          limpiar={filtros.limpiar}
          hayFiltros={filtros.hayFiltros}
          conteo={isLoading ? '' : `${data?.count ?? 0} ${data?.count === 1 ? 'músico' : 'músicos'}`}
        />

        {/* Link a Music Discovery */}
        <div className="mb-8 rounded-card border border-azul/30 bg-azul-tint p-4 flex items-center justify-between flex-wrap gap-3">
          <div>
            <p className="font-body font-semibold text-text-primary text-sm">
              🎵 Búsqueda con IA
            </p>
            {/* Sobre el tinte azul, el texto tenue no llega a 4,5:1 (4,4): va el secundario */}
            <p className="font-body text-text-secondary text-[13px]">
              Describe en lenguaje natural qué tipo de música buscas y nuestra IA encontrará músicos para ti.
            </p>
          </div>
          <Link
            to={ROUTES.MUSIC_DISCOVERY}
            className="rounded-btn bg-azul-fill text-on-azul font-body text-sm font-semibold px-4 py-2 no-underline hover:bg-azul-fill/90 transition-colors flex-none"
          >
            Probar →
          </Link>
        </div>

        {/* Grid */}
        {isLoading ? (
          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-6">
            {Array.from({ length: 9 }).map((_, i) => (
              <div key={i} className="rounded-card border border-border bg-bg-card animate-pulse h-52" />
            ))}
          </div>
        ) : musicians.length === 0 ? (
          <div className="flex flex-col items-center gap-3 py-24 text-text-muted">
            <Music size={40} className="opacity-30" />
            <p className="font-body text-sm">No se encontraron músicos con esos criterios.</p>
          </div>
        ) : (
          <Escalonado className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-6">
            {musicians.map((musician) => (
              <Link
                key={musician.id}
                to={ROUTES.MUSICIAN_DETAIL(musician.slug)}
                className="no-underline"
              >
                <Card className="p-5 hover:shadow-card transition-shadow cursor-pointer group">
                  {/* Avatar */}
                  <div className="w-14 h-14 rounded-full bg-azul-tint flex items-center justify-center mb-4">
                    {musician.profile_image_url ? (
                      <img src={musician.profile_image_url} alt="" className="w-14 h-14 rounded-full object-cover" />
                    ) : (
                      <span className="font-display font-bold text-azul text-2xl">
                        {musician.artistic_name.charAt(0)}
                      </span>
                    )}
                  </div>

                  <h2 className="font-display font-bold text-text-primary text-[16px] mb-1 group-hover:text-azul transition-colors line-clamp-1">
                    {musician.artistic_name}
                  </h2>

                  <div className="flex flex-wrap gap-1.5 mb-3">
                    <Badge variant="azul" className="text-[10px]">
                      {AGGREGATION_TYPE_LABELS[musician.aggregation_type] ?? musician.aggregation_type}
                    </Badge>
                    {musician.is_verified && (
                      <Badge variant="selva" className="text-[10px]">Verificado</Badge>
                    )}
                  </div>

                  {musician.city && (
                    <p className="font-body text-text-muted text-[12px] mb-2">📍 {musician.city}</p>
                  )}

                  {musician.genres.length > 0 && (
                    <div className="flex flex-wrap gap-1 mb-3">
                      {musician.genres.slice(0, 3).map((genre) => (
                        <span
                          key={genre.id}
                          className="rounded-tag bg-bg-card border border-border px-2 py-0.5 font-body text-[10px] text-text-muted"
                        >
                          {genre.name}
                        </span>
                      ))}
                    </div>
                  )}

                  {/* Social icons */}
                  <div className="flex gap-3 mt-2">
                    {musician.spotify_url && (
                      <FaSpotify size={16} className="text-text-muted hover:text-selva transition-colors" />
                    )}
                    {musician.contact?.youtube_url && (
                      <FaYoutube size={16} className="text-text-muted hover:text-tierra transition-colors" />
                    )}
                  </div>
                </Card>
              </Link>
            ))}
          </Escalonado>
        )}
      </div>
    </div>
  )
}
