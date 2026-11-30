import { EsqueletoDePagina, Hueso } from '@/components/layout/page-loader'
import { cn } from '@/utils'

/** Formulario de edición: encabezado de la página y campos uno debajo del otro. */
export function FormSkeleton({ label, campos = 6, className }: { label: string; campos?: number; className?: string }) {
  return (
    <EsqueletoDePagina label={label} className="min-h-screen">
      <div className={cn('mx-auto w-full max-w-2xl px-4 py-8 pt-16', className)}>
        <div className="mb-6 space-y-2">
          <Hueso className="h-3 w-24" />
          <Hueso className="h-9 w-1/2" />
        </div>
        <div className="space-y-5">
          {Array.from({ length: campos }, (_, i) => (
            <div key={i} className="space-y-2">
              <Hueso className="h-3 w-28" />
              <Hueso className="h-10 w-full rounded-input" />
            </div>
          ))}
          <Hueso className="h-11 w-40 rounded-btn" />
        </div>
      </div>
    </EsqueletoDePagina>
  )
}
