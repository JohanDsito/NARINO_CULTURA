import { useCallback, useState, type ReactNode } from 'react'

import { VisorFoto } from '@/components/ui/visor-foto'
import { cn } from '@/utils'

/**
 * Una foto de perfil que se abre en grande al tocarla (V-0034). Sin foto (solo la inicial) se ve igual y no hace nada.
 * No va dentro de un enlace: es un botón.
 */
export function FotoAmpliable({
  src,
  nombre,
  className,
  children,
}: {
  src: string | null | undefined
  nombre: string
  className?: string
  children: ReactNode
}) {
  const [abierta, setAbierta] = useState(false)
  // Estable: el visor guarda al abrirse a dónde devolver el foco, y no debe volver a montarse en cada render
  const cerrar = useCallback(() => setAbierta(false), [])
  if (!src) return <>{children}</>
  return (
    <>
      <button
        type="button"
        aria-label={`Ver foto de perfil de ${nombre}`}
        onClick={() => setAbierta(true)}
        className={cn('cursor-zoom-in rounded-full focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-azul', className)}
      >
        {children}
      </button>
      {abierta && <VisorFoto src={src} nombre={nombre} onClose={cerrar} />}
    </>
  )
}
