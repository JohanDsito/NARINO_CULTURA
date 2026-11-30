import { EsqueletoDePagina, Hueso, Lineas } from '@/components/layout/page-loader'

/** Detalle de una obra: imagen 4:3 a la izquierda, datos y botones a la derecha (dos columnas desde lg). */
export function ArtworkDetailSkeleton({ label }: { label: string }) {
  return (
    <EsqueletoDePagina label={label} className="min-h-screen pt-16">
      <div className="mx-auto max-w-6xl px-6 py-8">
        <Hueso className="mb-6 h-4 w-32" />
        <div className="grid grid-cols-1 gap-12 lg:grid-cols-2">
          <Hueso className="aspect-[4/3] w-full rounded-card" />
          <div className="space-y-5">
            <Hueso className="h-5 w-24 rounded-full" />
            <Hueso className="h-9 w-3/4" />
            <Hueso className="h-4 w-1/3" />
            <Lineas cuantas={4} />
            <div className="grid grid-cols-2 gap-4 border-t border-border py-4">
              {Array.from({ length: 4 }, (_, i) => (
                <Hueso key={i} className="h-10" />
              ))}
            </div>
            <Hueso className="h-8 w-40" />
            <div className="flex flex-col gap-3">
              <Hueso className="h-11 w-full rounded-btn" />
              <Hueso className="h-11 w-full rounded-btn" />
            </div>
          </div>
        </div>
      </div>
    </EsqueletoDePagina>
  )
}
