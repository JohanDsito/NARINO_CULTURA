import type { PortfolioItem } from '@/api/portfolio.api'
import { Card } from '@/components/ui/card'

import { PortfolioMedia } from './portfolio-media'

/** «Fotos y videos» en el perfil público del artista. */
export function PortfolioGallery({ items }: { items: PortfolioItem[] }) {
  return (
    <section aria-labelledby="fotos-y-videos" className="mt-12">
      <div className="mb-8 flex items-center gap-4">
        <h2
          id="fotos-y-videos"
          className="whitespace-nowrap font-display font-bold text-text-primary"
          style={{ fontSize: '22px' }}
        >
          Fotos y videos
        </h2>
        <div className="h-[2px] flex-1" style={{ background: 'var(--magenta)' }} />
      </div>
      <div className="grid grid-cols-1 gap-6 md:grid-cols-2 lg:grid-cols-3">
        {items.map((item) => (
          <Card key={item.id} className="overflow-hidden p-0">
            <PortfolioMedia item={item} />
            <div className="p-4">
              <h3 className="font-display text-[15px] font-bold text-text-primary">{item.title}</h3>
              {item.description && (
                <p className="mt-1 font-body text-[13px] text-text-muted">{item.description}</p>
              )}
            </div>
          </Card>
        ))}
      </div>
    </section>
  )
}
