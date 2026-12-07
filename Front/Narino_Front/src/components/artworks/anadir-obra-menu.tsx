import { useEffect, useId, useRef, useState } from 'react'
import { useQuery } from '@tanstack/react-query'
import { ChevronDown, Music, Palette, Plus } from 'lucide-react'
import { Link } from 'react-router-dom'

import { getMyMusicianProfile } from '@/api/musicians.api'
import { Button } from '@/components/ui/button'
import { ROUTES } from '@/constants/routes'

const OPCION =
  'flex items-start gap-3 rounded-input px-3 py-2.5 no-underline hover:bg-bg-subtle focus:bg-bg-subtle focus:outline-none'

/**
 * «Añadir obra» del catálogo: el artista elige si es una obra de arte o una obra musical. Si todavía no tiene perfil
 * de músico, la opción musical se lo dice y lo lleva a crearlo. Escape o un clic fuera cierran el menú.
 */
export function AnadirObraMenu() {
  const [abierto, setAbierto] = useState(false)
  const panelId = useId()
  const raiz = useRef<HTMLDivElement>(null)

  const perfilMusical = useQuery({
    queryKey: ['musician-profile', 'me'],
    queryFn: getMyMusicianProfile,
    enabled: abierto,
    staleTime: 5 * 60 * 1000,
  })
  const sinPerfilMusical = perfilMusical.isSuccess && perfilMusical.data === null

  useEffect(() => {
    if (!abierto) return
    const alTeclado = (e: KeyboardEvent) => e.key === 'Escape' && setAbierto(false)
    const alClic = (e: MouseEvent) => {
      if (!raiz.current?.contains(e.target as Node)) setAbierto(false)
    }
    document.addEventListener('keydown', alTeclado)
    document.addEventListener('mousedown', alClic)
    return () => {
      document.removeEventListener('keydown', alTeclado)
      document.removeEventListener('mousedown', alClic)
    }
  }, [abierto])

  return (
    <div ref={raiz} className="relative">
      <Button
        variant="primary"
        className="gap-2"
        aria-expanded={abierto}
        aria-controls={panelId}
        onClick={() => setAbierto((v) => !v)}
      >
        <Plus size={16} aria-hidden /> Añadir obra <ChevronDown size={14} aria-hidden />
      </Button>
      {abierto && (
        <div
          id={panelId}
          className="absolute right-0 z-20 mt-2 w-72 space-y-1 rounded-card border border-border bg-bg-card p-2 shadow-card"
        >
          <p className="px-3 pt-1 pb-2 font-body text-[12px] text-text-muted">¿Qué quieres añadir?</p>
          <Link to={ROUTES.DASHBOARD.ARTWORKS_NEW} className={OPCION}>
            <Palette size={18} className="mt-0.5 text-magenta" aria-hidden />
            <span>
              <span className="block font-body text-sm font-semibold text-text-primary">Obra de arte</span>
              <span className="block font-body text-[12px] text-text-muted">Pintura, escultura, artesanía, fotografía…</span>
            </span>
          </Link>
          <Link
            to={sinPerfilMusical ? ROUTES.DASHBOARD.MUSICIAN.PROFILE : ROUTES.DASHBOARD.MUSICIAN.WORKS_NEW}
            className={OPCION}
          >
            <Music size={18} className="mt-0.5 text-azul" aria-hidden />
            <span>
              <span className="block font-body text-sm font-semibold text-text-primary">Obra musical</span>
              <span className="block font-body text-[12px] text-text-muted">
                {sinPerfilMusical
                  ? 'Primero crea tu perfil de músico; después añades la obra.'
                  : 'Canción, video, presentación en vivo o podcast'}
              </span>
            </span>
          </Link>
        </div>
      )}
    </div>
  )
}
