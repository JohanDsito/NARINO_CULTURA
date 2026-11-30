import { EsqueletoDePagina, Hueso } from '@/components/layout/page-loader'

/** Detalle de un pedido: resumen arriba y una fila por obra comprada. */
export function OrderDetailSkeleton({ label }: { label: string }) {
  return (
    <EsqueletoDePagina label={label} className="min-h-screen pt-16">
      <div className="mx-auto max-w-4xl space-y-6 px-6 py-8">
        <Hueso className="h-9 w-1/2" />
        <Hueso className="h-24 w-full rounded-card" />
        {Array.from({ length: 3 }, (_, i) => (
          <div key={i} className="flex items-center gap-4">
            <Hueso className="h-16 w-16 flex-none rounded-md" />
            <div className="flex-1 space-y-2">
              <Hueso className="h-4 w-1/2" />
              <Hueso className="h-3 w-1/4" />
            </div>
          </div>
        ))}
      </div>
    </EsqueletoDePagina>
  )
}
