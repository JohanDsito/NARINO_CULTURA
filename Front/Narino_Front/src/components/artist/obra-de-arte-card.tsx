import { Link } from 'react-router-dom'

import { ArtworkImage } from '@/components/artworks/artwork-image'
import { Badge } from '@/components/ui/badge'
import { Button } from '@/components/ui/button'
import { Card } from '@/components/ui/card'
import { artworkStatus } from '@/constants/labels'
import { ROUTES } from '@/constants/routes'
import type { Artwork } from '@/types'
import { formatCurrency } from '@/utils'

/** Una obra de arte en el perfil público de quien la hizo: foto completa, título, autor, precio y estado. */
export function ObraDeArteCard({ artwork, autor }: { artwork: Artwork; autor: string }) {
  const mainImage =
    artwork.main_image_url ||
    artwork.images.find((img) => img.order === 0)?.image_url ||
    artwork.images[0]?.image_url ||
    ''

  return (
    <Link to={ROUTES.ARTWORK_DETAIL(artwork.id)} className="no-underline">
      <Card className="p-0 overflow-hidden group cursor-pointer hover:shadow-card transition-shadow">
        <div className="relative aspect-[4/3] overflow-hidden rounded-t-card">
          <ArtworkImage
            src={mainImage}
            alt={artwork.title}
            accent="magenta"
            className="object-contain bg-bg-subtle transition-transform duration-[350ms] ease-smooth group-hover:scale-105"
          />
          <div className="absolute inset-0 bg-volcan/80 opacity-0 group-hover:opacity-100 transition-opacity duration-300 flex items-center justify-center">
            <Button variant="gold" className="text-xs">Ver obra</Button>
          </div>
        </div>
        <div className="p-4">
          <h3 className="font-display font-bold text-text-primary text-[15px] mb-1 line-clamp-1">{artwork.title}</h3>
          <p className="font-body text-text-muted text-[12px] mb-2">{autor}</p>
          <div className="flex items-center justify-between">
            <p className="font-body font-bold text-naranja text-[15px]">{formatCurrency(parseFloat(artwork.price))}</p>
            <Badge variant={artworkStatus(artwork.status).variant}>{artworkStatus(artwork.status).label}</Badge>
          </div>
        </div>
      </Card>
    </Link>
  )
}
