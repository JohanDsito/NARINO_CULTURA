import { EsqueletoDePagina, Hueso, Lineas } from '@/components/layout/page-loader'

/** Sala de subasta: obra y pujas en dos tercios, panel para pujar al lado (desde lg). */
export function AuctionRoomSkeleton({ label }: { label: string }) {
  return (
    <EsqueletoDePagina label={label} className="min-h-screen pt-16">
      <div className="mx-auto max-w-5xl px-6 py-8">
        <div className="grid grid-cols-1 gap-8 lg:grid-cols-3">
          <div className="space-y-6 lg:col-span-2">
            <Hueso className="aspect-[4/3] w-full rounded-card" />
            <Hueso className="h-8 w-2/3" />
            <Lineas cuantas={3} />
          </div>
          <Hueso className="h-80 w-full rounded-card" />
        </div>
      </div>
    </EsqueletoDePagina>
  )
}
