import type { ReactNode } from 'react'

import { Label } from '@/components/ui/label'
import { cn } from '@/utils'

/**
 * Campo de formulario: etiqueta, el control (input, select…) y, debajo, el error o una ayuda.
 * Reemplaza el bloque que se repetía en cada formulario (etiqueta + control + `<p className="text-xs text-error">`).
 */
export function FormField({
  id,
  label,
  error,
  hint,
  className,
  children,
}: {
  /** Id del control, para que la etiqueta apunte a él. */
  id: string
  label: ReactNode
  /** Mensaje de error de validación; si hay, reemplaza a la ayuda. */
  error?: string
  /** Texto de ayuda cuando no hay error. */
  hint?: ReactNode
  className?: string
  children: ReactNode
}) {
  return (
    <div className={cn('space-y-1', className)}>
      <Label htmlFor={id} className="text-xs font-medium">
        {label}
      </Label>
      {children}
      {error ? (
        <p className="text-xs text-error motion-safe:animate-aparecer">{error}</p>
      ) : hint ? (
        <p className="text-xs text-text-secondary">{hint}</p>
      ) : null}
    </div>
  )
}
