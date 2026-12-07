import type { ImgHTMLAttributes } from 'react'

import { cn } from '@/utils'

interface FotoCompletaProps extends Omit<ImgHTMLAttributes<HTMLImageElement>, 'className'> {
  src: string
  alt: string
  /** Imagen pequeña para el fondo difuminado; sin ella se usa `src` (la misma descarga, del caché). */
  fondoSrc?: string
  /** Clases del recuadro (tamaño, bordes, transiciones). */
  className?: string
  /** Clases de la foto. */
  fotoClassName?: string
}

/**
 * Una foto que se ve completa dentro de un recuadro de cualquier proporción: la foto va entera (`object-contain`)
 * sobre una copia suya ampliada y difuminada que llena lo que sobra. Así un afiche vertical o una obra alta no
 * pierden la parte de arriba ni la de abajo, y la tarjeta no queda con franjas vacías.
 */
export function FotoCompleta({ src, alt, fondoSrc, className, fotoClassName, ...img }: FotoCompletaProps) {
  return (
    <div className={cn('relative h-full w-full overflow-hidden bg-bg-subtle', className)}>
      <img
        src={fondoSrc ?? src}
        alt=""
        aria-hidden="true"
        loading={img.loading}
        decoding="async"
        data-fondo-foto=""
        className="absolute inset-0 h-full w-full scale-110 object-cover opacity-60 blur-2xl"
      />
      <img src={src} alt={alt} {...img} className={cn('relative h-full w-full object-contain', fotoClassName)} />
    </div>
  )
}
