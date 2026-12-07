import { useSearchParams } from 'react-router-dom'

import { AnadirObraMenu } from '@/components/artworks/anadir-obra-menu'
import { CatalogoArte } from '@/components/artworks/catalogo-arte'
import { PageShell } from '@/components/layout/page-shell'
import { CatalogoMusical } from '@/components/musician/catalogo-musical'
import { ROLE } from '@/constants/roles'
import { useAuthStore } from '@/store/authStore'

const PESTANAS = [
  { valor: 'arte', etiqueta: 'Obras de arte' },
  { valor: 'musica', etiqueta: 'Obras musicales' },
] as const

/**
 * Catálogo de obras: dos pestañas que comparten la página, las obras de arte y las obras musicales (en orden de
 * llegada). La pestaña va en la dirección (`?tipo=musica`) para poder compartirla. El artista ve «Añadir obra», que
 * le pregunta si es de arte o musical.
 */
export default function ArtworksCatalogPage() {
  const [params, setParams] = useSearchParams()
  const musica = params.get('tipo') === 'musica'
  const esArtista = useAuthStore((s) => s.user?.role === ROLE.artist)

  function elegir(valor: (typeof PESTANAS)[number]['valor']) {
    setParams(valor === 'musica' ? { tipo: 'musica' } : {}, { replace: true })
  }

  return (
    <div className="min-h-screen pt-16">
      <PageShell
        eyebrow={musica ? 'Música' : 'Artes plásticas'}
        accent={musica ? 'azul' : 'magenta'}
        title="Catálogo de Obras"
        subtitle={
          musica
            ? 'Canciones, videos y presentaciones de músicos nariñenses, de la más reciente a la más antigua'
            : 'Arte nariñense disponible para adquirir o subastar'
        }
        actions={esArtista ? <AnadirObraMenu /> : undefined}
      />

      <div className="mx-auto max-w-6xl px-6 py-8">
        <div role="tablist" aria-label="Tipo de obra" className="flex gap-2 mb-6 border-b border-border">
          {PESTANAS.map(({ valor, etiqueta }) => {
            const activa = (valor === 'musica') === musica
            return (
              <button
                key={valor}
                type="button"
                role="tab"
                aria-selected={activa}
                onClick={() => elegir(valor)}
                className={`px-4 py-2 font-body text-sm font-medium transition-colors border-b-2 -mb-px ${
                  activa
                    ? valor === 'musica'
                      ? 'border-azul text-azul'
                      : 'border-magenta text-magenta'
                    : 'border-transparent text-text-muted hover:text-text-primary'
                }`}
              >
                {etiqueta}
              </button>
            )
          })}
        </div>

        <div role="tabpanel" aria-label={musica ? 'Obras musicales' : 'Obras de arte'}>
          {musica ? <CatalogoMusical /> : <CatalogoArte />}
        </div>
      </div>
    </div>
  )
}
