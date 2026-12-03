import { useMemo, useState } from 'react'
import { keepPreviousData, useQuery } from '@tanstack/react-query'
import { Link } from 'react-router-dom'
import { Search, Users } from 'lucide-react'
import { getArtistFilterOptions, listArtistProfiles } from '@/api/artists.api'
import { FiltrosDirectorio } from '@/components/directorio/filtros-directorio'
import { useFiltrosUrl } from '@/hooks/useFiltrosUrl'
import { listMusicians } from '@/api/musicians.api'
import { Card } from '@/components/ui/card'
import { Badge } from '@/components/ui/badge'
import { PageShell } from '@/components/layout/page-shell'
import { ENDORSEMENT_LABEL } from '@/constants/labels'
import { ROUTES } from '@/constants/routes'
import { useDebouncedValue } from '@/hooks/useDebouncedValue'
import { Escalonado } from '@/components/layout/escalonado'
import { PestanasSeccion } from '@/components/layout/pestanas-seccion'
import { PESTANAS_ARTISTAS } from '@/constants/secciones'
import { FotoAmpliable } from '@/components/ui/foto-ampliable'

/** Máximo que acepta el backend por página (`max_page_size`). */
const ARTISTS_PAGE_SIZE = 100

/** Filtros del directorio en la URL (V-0034). */
const FILTROS = ['disciplina', 'ciudad', 'oficio', 'respaldo', 'orden'] as const

const ORDEN_ARTISTAS = [
  { valor: '', texto: 'Más recientes' },
  { valor: 'artistic_name', texto: 'Nombre (A–Z)' },
  { valor: '-followers_count', texto: 'Más seguidos' },
]

const opciones = (valores: string[] = []) => valores.map((v) => ({ valor: v, texto: v }))

export default function ArtistsPage() {
  const [search, setSearch] = useState('')
  const term = useDebouncedValue(search.trim(), 300)
  const filtros = useFiltrosUrl(FILTROS)
  const { disciplina, ciudad, oficio, respaldo, orden } = filtros.valores
  // El orden no deja a nadie por fuera: no cuenta como filtro para el aviso de «sin resultados»
  const filtrando = Boolean(disciplina || ciudad || oficio || respaldo)

  const { data: opcionesFiltro } = useQuery({
    queryKey: ['artists', 'filter-options'],
    queryFn: getArtistFilterOptions,
    staleTime: 10 * 60 * 1000,
  })

  // La búsqueda la hace el servidor (?search= en nombre artístico, nombre real, disciplina, ciudad y
  // biografía): encuentra artistas que no están en la primera página. Se espera a que la persona deje de
  // escribir y se mantiene la lista anterior mientras llega la nueva.
  const { data: artists = [], isLoading } = useQuery({
    queryKey: ['artists', term, disciplina, ciudad, oficio, respaldo, orden],
    queryFn: () =>
      listArtistProfiles({
        search: term || undefined,
        page_size: ARTISTS_PAGE_SIZE,
        discipline: disciplina || undefined,
        city: ciudad || undefined,
        service: oficio || undefined,
        endorsed: respaldo === 'si' ? true : undefined,
        ordering: orden || undefined,
      }),
    placeholderData: keepPreviousData,
    staleTime: 2 * 60 * 1000,
  })

  const { data: musiciansData } = useQuery({
    queryKey: ['musicians-user-ids'],
    queryFn: () => listMusicians({ page_size: 500 }),
    staleTime: 5 * 60 * 1000,
  })

  const musicianUserIds = useMemo(() => {
    const ids = new Set<string>()
    musiciansData?.results.forEach((m) => ids.add(m.user_id))
    return ids
  }, [musiciansData])

  // Este directorio es de artistas visuales: se dejan fuera los perfiles sin disciplina y los músicos
  const visualArtists = useMemo(
    () => artists.filter((a) => Boolean(a.discipline?.trim()) && !musicianUserIds.has(a.user_id)),
    [artists, musicianUserIds],
  )

  return (
    <div className="min-h-screen pt-16">
      <PestanasSeccion etiqueta="Artistas y músicos" pestanas={PESTANAS_ARTISTAS} />
      <PageShell
        eyebrow="Artistas visuales"
        accent="magenta"
        title="Artistas de Nariño"
        subtitle="Descubre los creadores visuales del departamento"
      />

      <div className="mx-auto max-w-6xl px-6 py-8">
        {/* Buscador */}
        <div className="relative mb-8 max-w-md">
          <Search
            size={16}
            className="absolute left-3 top-1/2 -translate-y-1/2 text-text-muted pointer-events-none"
          />
          <input
            type="search"
            placeholder="Buscar artistas"
            aria-label="Buscar artistas"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            className="w-full rounded-input border border-border bg-bg-card pl-9 pr-4 py-2.5 font-body text-sm text-text-primary placeholder:text-text-muted focus:outline-none focus:border-azul focus:ring-2 focus:ring-azul/25"
          />
        </div>

        <FiltrosDirectorio
          etiqueta="Filtros de artistas"
          desplegables={[
            { clave: 'disciplina', etiqueta: 'Disciplina', todos: 'Todas', opciones: opciones(opcionesFiltro?.disciplines) },
            { clave: 'ciudad', etiqueta: 'Ciudad', todos: 'Todas', opciones: opciones(opcionesFiltro?.cities) },
            { clave: 'oficio', etiqueta: 'Oficio', todos: 'Todos', opciones: opciones(opcionesFiltro?.services) },
          ]}
          interruptor={{ clave: 'respaldo', etiqueta: 'Con respaldo de Corpocarnaval' }}
          orden={ORDEN_ARTISTAS}
          valores={filtros.valores}
          poner={(clave, valor) => filtros.poner(clave as (typeof FILTROS)[number], valor)}
          limpiar={filtros.limpiar}
          hayFiltros={filtros.hayFiltros}
          conteo={isLoading ? '' : `${visualArtists.length} ${visualArtists.length === 1 ? 'artista' : 'artistas'}`}
        />

        {/* Grid */}
        {isLoading ? (
          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-6">
            {Array.from({ length: 6 }).map((_, i) => (
              <div key={i} className="rounded-card border border-border bg-bg-card animate-pulse">
                <div className="h-40 bg-bg-subtle rounded-t-card" />
                <div className="p-5 space-y-2">
                  <div className="h-4 bg-bg-subtle rounded w-3/4" />
                  <div className="h-3 bg-bg-subtle rounded w-1/2" />
                </div>
              </div>
            ))}
          </div>
        ) : visualArtists.length === 0 ? (
          <div className="flex flex-col items-center gap-3 py-24 text-text-muted">
            <Users size={40} className="opacity-30" />
            <p className="font-body text-sm">
              {search
                ? 'Sin resultados para tu búsqueda.'
                : filtrando
                  ? 'Ningún artista coincide con los filtros.'
                  : 'No hay artistas disponibles.'}
            </p>
          </div>
        ) : (
          <Escalonado className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-6 items-stretch">
            {visualArtists.map((artist) => (
              // La tarjeta entera lleva al perfil (el enlace del nombre la cubre) y la foto, que va encima, se abre en
              // grande (V-0034): un botón no puede ir dentro de un enlace
              <Card
                key={artist.id}
                className="relative p-0 overflow-hidden group cursor-pointer hover:shadow-card transition-shadow h-full flex flex-col"
              >
                  {/* Avatar */}
                  <div className="h-44 flex-none flex items-center justify-center bg-gradient-to-br from-magenta-tint to-naranja-tint">
                    {artist.profile_image_url ? (
                      <FotoAmpliable src={artist.profile_image_url} nombre={artist.artistic_name} className="relative z-10 block">
                        <img
                          src={artist.profile_image_url}
                          alt=""
                          loading="lazy"
                          width={112}
                          height={112}
                          className="h-28 w-28 rounded-full object-cover ring-2 ring-magenta/40"
                        />
                      </FotoAmpliable>
                    ) : (
                      <span className="font-display text-magenta font-extrabold text-5xl">
                        {artist.artistic_name.charAt(0)}
                      </span>
                    )}
                  </div>

                  {/* Contenido — flex-1 para que todas las cards estiren igual */}
                  <div className="flex flex-1 flex-col justify-between p-5">
                    <div className="space-y-1.5">
                      <h2 className="font-display font-bold text-text-primary text-[17px] group-hover:text-magenta transition-colors line-clamp-1">
                        <Link
                          to={ROUTES.ARTIST_DETAIL(artist.slug)}
                          className="text-inherit no-underline after:absolute after:inset-0 after:content-['']"
                        >
                          {artist.artistic_name}
                        </Link>
                      </h2>
                      {/* Disciplina — siempre ocupa la misma línea */}
                      <p className="font-body text-text-muted text-[13px] line-clamp-1 min-h-[18px]">
                        {artist.discipline}
                      </p>
                      {/* Ciudad — siempre ocupa la misma línea */}
                      <p className="font-body text-text-muted text-[12px] min-h-[18px]">
                        {artist.city ? `📍 ${artist.city}` : ''}
                      </p>
                    </div>

                    <div className="flex items-center justify-between pt-3 mt-2 border-t border-border">
                      <span className="font-body text-[12px] text-text-muted">
                        {artist.followers_count}{' '}
                        {artist.followers_count === 1 ? 'seguidor' : 'seguidores'}
                      </span>
                      {artist.is_endorsed ? (
                        <Badge variant="oro" className="text-[10px]">{ENDORSEMENT_LABEL}</Badge>
                      ) : (
                        artist.is_public && <Badge variant="selva" className="text-[10px]">Público</Badge>
                      )}
                    </div>
                  </div>
              </Card>
            ))}
          </Escalonado>
        )}
      </div>
    </div>
  )
}
