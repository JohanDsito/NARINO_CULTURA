import type { ReactNode } from 'react'
import { Link } from 'react-router-dom'

import { ArtworkImage } from '@/components/artworks/artwork-image'
import { Badge } from '@/components/ui/badge'
import { Card } from '@/components/ui/card'
import { artworkStatus } from '@/constants/labels'
import { ROUTES } from '@/constants/routes'
import type { Artwork } from '@/types'
import { formatCurrency } from '@/utils'

interface ArtworkCardProps {
  artwork: Artwork
  /** Línea extra debajo del precio, por ejemplo el motivo de una recomendación. */
  footer?: ReactNode
}

/** Tarjeta de obra del catálogo y de las recomendaciones del inicio. */
export function ArtworkCard({ artwork, footer }: ArtworkCardProps) {
  const mainImage = artwork.main_image_url || artwork.images[0]?.image_url || ''
  return (
    <Link to={ROUTES.ARTWORK_DETAIL(artwork.id)} className="no-underline">
      <Card className="p-0 overflow-hidden group hover:shadow-card transition-shadow cursor-pointer">
        <div className="relative aspect-[4/3] overflow-hidden rounded-t-card">
          <ArtworkImage
            src={mainImage}
            alt={artwork.title}
            accent="magenta"
            className="object-contain bg-bg-subtle transition-transform duration-[350ms] group-hover:scale-105"
          />
          {artwork.status !== 'DISPONIBLE' && (
            <div className="absolute top-2 right-2">
              <Badge variant={artwork.status === 'EN_SUBASTA' ? 'oro' : 'secondary'}>
                {artworkStatus(artwork.status).label}
              </Badge>
            </div>
          )}
        </div>
        <div className="p-4">
          <h2 className="font-display font-bold text-text-primary text-[14px] mb-1 line-clamp-1 group-hover:text-magenta transition-colors">
            {artwork.title}
          </h2>
          {artwork.artist_name && (
            <p className="font-body text-text-secondary text-[13px] mb-1 line-clamp-1">de {artwork.artist_name}</p>
          )}
          {artwork.category_detail && (
            <p className="font-body text-text-muted text-[12px] mb-2">{artwork.category_detail.name}</p>
          )}
          <p className="font-body font-bold text-naranja text-[15px]">{formatCurrency(parseFloat(artwork.price))}</p>
          {footer}
        </div>
      </Card>
    </Link>
  )
}
