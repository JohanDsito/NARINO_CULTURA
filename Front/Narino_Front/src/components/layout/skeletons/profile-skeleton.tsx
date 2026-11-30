import { EsqueletoDePagina, Hueso, Lineas } from '@/components/layout/page-loader'

/** Perfil público (artista o músico): avatar, nombre, biografía y cifras; debajo, una cuadrícula de tarjetas. */
export function ProfileSkeleton({ label }: { label: string }) {
  return (
    <EsqueletoDePagina label={label} className="min-h-screen pt-16">
      <div className="px-6 pb-14 pt-14 md:px-16">
        <div className="mx-auto flex max-w-5xl flex-col items-start gap-10 md:flex-row">
          <Hueso className="h-28 w-28 flex-none rounded-full md:h-36 md:w-36" />
          <div className="w-full flex-1 space-y-4">
            <Hueso className="h-4 w-28" />
            <Hueso className="h-10 w-2/3" />
            <Lineas cuantas={3} className="max-w-2xl" />
          </div>
          <div className="flex gap-6 md:flex-col md:gap-4">
            <Hueso className="h-12 w-20" />
            <Hueso className="h-12 w-20" />
          </div>
        </div>
      </div>
      <div className="mx-auto grid max-w-5xl grid-cols-1 gap-6 px-6 py-12 sm:grid-cols-2 md:px-16 lg:grid-cols-3">
        {Array.from({ length: 3 }, (_, i) => (
          <Hueso key={i} className="aspect-[4/3] w-full rounded-card" />
        ))}
      </div>
    </EsqueletoDePagina>
  )
}
