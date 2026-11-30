import { EsqueletoDePagina, Hueso } from '@/components/layout/page-loader'

/** Cuadrícula de fotos y videos del portafolio (dentro de la página, debajo de su encabezado). */
export function MediaGridSkeleton({ label }: { label: string }) {
  return (
    <EsqueletoDePagina label={label} className="grid grid-cols-1 gap-6 md:grid-cols-2 lg:grid-cols-3">
      {Array.from({ length: 6 }, (_, i) => (
        <Hueso key={i} className="aspect-video w-full rounded-card" />
      ))}
    </EsqueletoDePagina>
  )
}
