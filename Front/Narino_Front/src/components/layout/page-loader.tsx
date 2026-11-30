import type { ReactNode } from 'react'

import { cn } from '@/utils'

/**
 * Indicador de carga. Con `fullPage` ocupa el alto de una pantalla, igual que las páginas que reemplaza:
 * así el pie de página no se ve mientras carga ni salta cuando llega el contenido (menos CLS).
 */
export function PageLoader({ label = 'Cargando…', fullPage = false }: { label?: string; fullPage?: boolean }) {
  return (
    <div
      className={cn(
        'mx-auto flex w-full max-w-5xl items-center justify-center px-4',
        fullPage ? 'min-h-screen pt-16' : 'min-h-[60vh]',
      )}
    >
      <div className="flex items-center gap-3 text-sm text-text-secondary" role="status" aria-live="polite">
        <div className="h-4 w-4 animate-spin rounded-full border-2 border-text-muted border-t-transparent" />
        <span>{label}</span>
      </div>
    </div>
  )
}

/*
 * Piezas de los esqueletos de página (V-0011). Viven aquí porque este archivo ya va en el paquete inicial (el router
 * usa PageLoader): así cada esqueleto queda dentro del chunk de su página y no suma pedidos de red antes del LCP.
 */

/** Bloque gris con brillo de carga (la única animación infinita del sitio, solo de opacidad). */
export function Hueso({ className }: { className?: string }) {
  return <div className={cn('motion-safe:animate-brillo rounded-md bg-bg-subtle', className)} />
}

/** Párrafo de `cuantas` líneas; la última, más corta. */
export function Lineas({ cuantas, className }: { cuantas: number; className?: string }) {
  return (
    <div className={cn('space-y-2', className)}>
      {Array.from({ length: cuantas }, (_, i) => (
        <Hueso key={i} className={cn('h-3', i === cuantas - 1 ? 'w-2/3' : 'w-full')} />
      ))}
    </div>
  )
}

/**
 * Esqueleto de una página mientras llegan sus datos: bloques con el alto aproximado del contenido en lugar de un
 * cargador pequeño, así el pie no sube y nada se empuja al llegar (CLS). El texto de carga queda para lectores de
 * pantalla; sr-only es absoluto, así que no ocupa una celda cuando el contenedor es una grilla.
 */
export function EsqueletoDePagina({
  label,
  className,
  children,
}: {
  label: string
  className?: string
  children: ReactNode
}) {
  return (
    <div role="status" aria-live="polite" className={className}>
      <span className="sr-only">{label}</span>
      {children}
    </div>
  )
}
