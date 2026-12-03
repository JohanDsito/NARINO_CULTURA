import type { ReactNode } from 'react'

/**
 * Encabezado de cada sección del panel de administración. El marco (AdminLayout) ya deja el espacio de la barra
 * superior y fija el ancho: aquí solo van el título, una línea de contexto y las acciones de la sección.
 */
export function AdminPageHeader({
  title,
  subtitle,
  actions,
}: {
  title: string
  subtitle?: ReactNode
  actions?: ReactNode
}) {
  return (
    <header className="mb-6 flex flex-col gap-3 sm:flex-row sm:items-end sm:justify-between">
      <div className="min-w-0 space-y-1">
        <h1 className="text-2xl font-extrabold tracking-tight text-text-primary md:text-3xl">{title}</h1>
        {subtitle ? <p className="text-sm text-text-secondary">{subtitle}</p> : null}
      </div>
      {actions ? <div className="flex shrink-0 flex-wrap items-center gap-2">{actions}</div> : null}
    </header>
  )
}
