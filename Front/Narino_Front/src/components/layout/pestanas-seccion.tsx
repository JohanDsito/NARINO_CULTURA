import { Link, useLocation } from 'react-router-dom'

import type { PestanaSeccion } from '@/constants/secciones'
import { cn } from '@/utils'

/**
 * Pestañas internas de una sección de la barra (V-0033): «Artistas | Músicos» y «Tienda | Subastas». Cada pestaña es
 * una página con su ruta, así que son enlaces de navegación, con `aria-current` en la que está abierta.
 */
export function PestanasSeccion({ etiqueta, pestanas }: { etiqueta: string; pestanas: readonly PestanaSeccion[] }) {
  const { pathname } = useLocation()
  return (
    <nav aria-label={etiqueta} className="mx-auto max-w-7xl px-6 pt-6 md:px-16">
      <div className="flex gap-2 border-b border-border">
        {pestanas.map(({ to, label }) => {
          const activa = pathname === to
          return (
            <Link
              key={to}
              to={to}
              aria-current={activa ? 'page' : undefined}
              className={cn(
                '-mb-px border-b-2 px-4 py-2 font-body text-sm font-medium no-underline transition-colors',
                activa ? 'border-azul text-text-primary' : 'border-transparent text-text-secondary hover:text-text-primary',
              )}
            >
              {label}
            </Link>
          )
        })}
      </div>
    </nav>
  )
}
