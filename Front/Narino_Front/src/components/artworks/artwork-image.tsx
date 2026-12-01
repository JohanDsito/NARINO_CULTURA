import { useState } from 'react'
import { Palette } from 'lucide-react'

import type { SectionAccent } from '@/components/layout/page-shell'
import { cn } from '@/utils'
import { optimizeImage, optimizedSrcSet } from '@/utils/cloudinary'

const PLACEHOLDER: Record<SectionAccent, { bg: string; icon: string }> = {
  azul: { bg: 'from-azul-tint to-naranja-tint', icon: 'text-azul' },
  tomate: { bg: 'from-tomate-tint to-naranja-tint', icon: 'text-tomate' },
  naranja: { bg: 'from-naranja-tint to-oro-tint', icon: 'text-naranja' },
  oro: { bg: 'from-oro-tint to-naranja-tint', icon: 'text-oro' },
  magenta: { bg: 'from-magenta-tint to-naranja-tint', icon: 'text-magenta' },
  verde: { bg: 'from-verde-tint to-azul-tint', icon: 'text-verde' },
}

interface ArtworkImageProps {
  src?: string | null
  alt: string
  /** Color de la sección: el recuadro sin foto usa su tinte (catálogo magenta, tienda naranja…) */
  accent?: SectionAccent
  className?: string
  iconSize?: number
  /** Ancho en píxeles que se pide a Cloudinary (el doble del que ocupa, por las pantallas de alta densidad). */
  width?: number
  /** La imagen principal de la página (su LCP): se pide de inmediato y con prioridad alta, no de forma diferida. */
  priority?: boolean
  /** Ancho que ocupa en pantalla (atributo `sizes`): con él se ofrecen varios tamaños y el teléfono baja uno chico. */
  sizes?: string
  /** Avisa cuando la foto terminó de cargar o falló (para pedir lo secundario después del LCP). */
  onSettled?: () => void
}

/**
 * Imagen de una obra. Sin foto (o si no carga) muestra un recuadro con el tinte de la sección y una paleta,
 * como la app. Reemplaza las imágenes de relleno de placehold.co (marrones y externas).
 */
export function ArtworkImage({
  src,
  alt,
  accent = 'magenta',
  className,
  iconSize = 36,
  width = 600,
  priority = false,
  sizes,
  onSettled,
}: ArtworkImageProps) {
  const [failed, setFailed] = useState(false)

  if (src && !failed) {
    return (
      <img
        src={optimizeImage(src, width)}
        srcSet={sizes ? optimizedSrcSet(src, [400, 800, 1200]) : undefined}
        sizes={sizes}
        alt={alt}
        loading={priority ? 'eager' : 'lazy'}
        fetchPriority={priority ? 'high' : 'auto'}
        onLoad={onSettled}
        onError={() => {
          setFailed(true)
          onSettled?.()
        }}
        className={cn('h-full w-full object-cover', className)}
      />
    )
  }

  const colors = PLACEHOLDER[accent]
  return (
    <div
      role="img"
      aria-label={alt}
      className={cn('flex h-full w-full items-center justify-center bg-gradient-to-br', colors.bg, className)}
    >
      <Palette size={iconSize} className={colors.icon} aria-hidden />
    </div>
  )
}
