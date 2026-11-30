import { EsqueletoDePagina, Hueso, Lineas } from '@/components/layout/page-loader'

/** Detalle de un evento: afiche 16:7 arriba, descripción en dos tercios y la ficha al lado (desde md). */
export function EventDetailSkeleton({ label }: { label: string }) {
  return (
    <EsqueletoDePagina label={label} className="min-h-screen pt-16">
      <div className="mx-auto max-w-4xl px-6 py-8">
        <Hueso className="mb-8 aspect-[16/7] w-full rounded-card" />
        <div className="grid grid-cols-1 gap-8 md:grid-cols-3">
          <div className="space-y-6 md:col-span-2">
            <Hueso className="h-9 w-3/4" />
            <Lineas cuantas={5} />
          </div>
          <Hueso className="h-64 w-full rounded-card" />
        </div>
      </div>
    </EsqueletoDePagina>
  )
}
