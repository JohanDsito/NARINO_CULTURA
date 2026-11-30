import type { PortfolioItem } from '@/api/portfolio.api'

/** La foto o el video de un elemento de «Fotos y videos». */
export function PortfolioMedia({ item }: { item: PortfolioItem }) {
  if (item.kind === 'VIDEO') {
    return (
      <video
        src={item.media_url}
        controls
        preload="metadata"
        aria-label={item.title}
        className="aspect-[4/3] w-full rounded-t-card bg-volcan object-cover"
      />
    )
  }
  return (
    <img
      src={item.media_url}
      alt={item.title}
      loading="lazy"
      className="aspect-[4/3] w-full rounded-t-card object-cover"
    />
  )
}
