import type { ReactNode } from 'react'

import { Skeleton } from '@/components/ui/skeleton'
import { cn } from '@/utils'

/**
 * Esqueletos de página (V-0011): mientras llegan los datos, cada página dibuja bloques con el alto aproximado de su
 * contenido en lugar de un cargador pequeño. Así el pie no sube y el contenido no empuja nada al llegar (CLS).
 * El texto de carga queda para lectores de pantalla.
 */
function Cargando({ label, className, children }: { label: string; className?: string; children: ReactNode }) {
  return (
    // Los bloques no tienen texto; sr-only es absoluto, así que no ocupa una celda cuando el contenedor es una grilla
    <div role="status" aria-live="polite" className={className}>
      <span className="sr-only">{label}</span>
      {children}
    </div>
  )
}

function Lineas({ cuantas, className }: { cuantas: number; className?: string }) {
  return (
    <div className={cn('space-y-2', className)}>
      {Array.from({ length: cuantas }, (_, i) => (
        <Skeleton key={i} className={cn('h-3', i === cuantas - 1 ? 'w-2/3' : 'w-full')} />
      ))}
    </div>
  )
}

/** Detalle de una obra: imagen 4:3 a la izquierda, datos y botones a la derecha (dos columnas desde lg). */
export function ArtworkDetailSkeleton({ label }: { label: string }) {
  return (
    <Cargando label={label} className="min-h-screen pt-16">
      <div className="mx-auto max-w-6xl px-6 py-8">
        <Skeleton className="mb-6 h-4 w-32" />
        <div className="grid grid-cols-1 gap-12 lg:grid-cols-2">
          <Skeleton className="aspect-[4/3] w-full rounded-card" />
          <div className="space-y-5">
            <Skeleton className="h-5 w-24 rounded-full" />
            <Skeleton className="h-9 w-3/4" />
            <Skeleton className="h-4 w-1/3" />
            <Lineas cuantas={4} />
            <div className="grid grid-cols-2 gap-4 border-t border-border py-4">
              {Array.from({ length: 4 }, (_, i) => (
                <Skeleton key={i} className="h-10" />
              ))}
            </div>
            <Skeleton className="h-8 w-40" />
            <div className="flex flex-col gap-3">
              <Skeleton className="h-11 w-full rounded-btn" />
              <Skeleton className="h-11 w-full rounded-btn" />
            </div>
          </div>
        </div>
      </div>
    </Cargando>
  )
}

/** Detalle de un evento: afiche 16:7 arriba, descripción en dos tercios y la ficha al lado (desde md). */
export function EventDetailSkeleton({ label }: { label: string }) {
  return (
    <Cargando label={label} className="min-h-screen pt-16">
      <div className="mx-auto max-w-4xl px-6 py-8">
        <Skeleton className="mb-8 aspect-[16/7] w-full rounded-card" />
        <div className="grid grid-cols-1 gap-8 md:grid-cols-3">
          <div className="space-y-6 md:col-span-2">
            <Skeleton className="h-9 w-3/4" />
            <Lineas cuantas={5} />
          </div>
          <Skeleton className="h-64 w-full rounded-card" />
        </div>
      </div>
    </Cargando>
  )
}

/** Sala de subasta: obra y pujas en dos tercios, panel para pujar al lado (desde lg). */
export function AuctionRoomSkeleton({ label }: { label: string }) {
  return (
    <Cargando label={label} className="min-h-screen pt-16">
      <div className="mx-auto max-w-5xl px-6 py-8">
        <div className="grid grid-cols-1 gap-8 lg:grid-cols-3">
          <div className="space-y-6 lg:col-span-2">
            <Skeleton className="aspect-[4/3] w-full rounded-card" />
            <Skeleton className="h-8 w-2/3" />
            <Lineas cuantas={3} />
          </div>
          <Skeleton className="h-80 w-full rounded-card" />
        </div>
      </div>
    </Cargando>
  )
}

/** Perfil público (artista o músico): avatar, nombre, biografía y cifras; debajo, una cuadrícula de tarjetas. */
export function ProfileSkeleton({ label }: { label: string }) {
  return (
    <Cargando label={label} className="min-h-screen pt-16">
      <div className="px-6 pb-14 pt-14 md:px-16">
        <div className="mx-auto flex max-w-5xl flex-col items-start gap-10 md:flex-row">
          <Skeleton className="h-28 w-28 flex-none rounded-full md:h-36 md:w-36" />
          <div className="w-full flex-1 space-y-4">
            <Skeleton className="h-4 w-28" />
            <Skeleton className="h-10 w-2/3" />
            <Lineas cuantas={3} className="max-w-2xl" />
          </div>
          <div className="flex gap-6 md:flex-col md:gap-4">
            <Skeleton className="h-12 w-20" />
            <Skeleton className="h-12 w-20" />
          </div>
        </div>
      </div>
      <div className="mx-auto grid max-w-5xl grid-cols-1 gap-6 px-6 py-12 sm:grid-cols-2 md:px-16 lg:grid-cols-3">
        {Array.from({ length: 3 }, (_, i) => (
          <Skeleton key={i} className="aspect-[4/3] w-full rounded-card" />
        ))}
      </div>
    </Cargando>
  )
}

/** Formulario de edición: encabezado de la página y campos uno debajo del otro. */
export function FormSkeleton({ label, campos = 6, className }: { label: string; campos?: number; className?: string }) {
  return (
    <Cargando label={label} className="min-h-screen">
      <div className={cn('mx-auto w-full max-w-2xl px-4 py-8 pt-16', className)}>
        <div className="mb-6 space-y-2">
          <Skeleton className="h-3 w-24" />
          <Skeleton className="h-9 w-1/2" />
        </div>
        <div className="space-y-5">
          {Array.from({ length: campos }, (_, i) => (
            <div key={i} className="space-y-2">
              <Skeleton className="h-3 w-28" />
              <Skeleton className="h-10 w-full rounded-input" />
            </div>
          ))}
          <Skeleton className="h-11 w-40 rounded-btn" />
        </div>
      </div>
    </Cargando>
  )
}

/** Detalle de un pedido: resumen arriba y una fila por obra comprada. */
export function OrderDetailSkeleton({ label }: { label: string }) {
  return (
    <Cargando label={label} className="min-h-screen pt-16">
      <div className="mx-auto max-w-4xl space-y-6 px-6 py-8">
        <Skeleton className="h-9 w-1/2" />
        <Skeleton className="h-24 w-full rounded-card" />
        {Array.from({ length: 3 }, (_, i) => (
          <div key={i} className="flex items-center gap-4">
            <Skeleton className="h-16 w-16 flex-none rounded-md" />
            <div className="flex-1 space-y-2">
              <Skeleton className="h-4 w-1/2" />
              <Skeleton className="h-3 w-1/4" />
            </div>
          </div>
        ))}
      </div>
    </Cargando>
  )
}

/** Cuadrícula de fotos y videos del portafolio (dentro de la página, debajo de su encabezado). */
export function MediaGridSkeleton({ label }: { label: string }) {
  return (
    <Cargando label={label} className="grid grid-cols-1 gap-6 md:grid-cols-2 lg:grid-cols-3">
      {Array.from({ length: 6 }, (_, i) => (
        <Skeleton key={i} className="aspect-video w-full rounded-card" />
      ))}
    </Cargando>
  )
}
