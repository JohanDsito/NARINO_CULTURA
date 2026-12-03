import type { HTMLAttributes } from 'react'
import { cn } from '@/utils'

export function Card({ className, children, ...props }: HTMLAttributes<HTMLDivElement>) {
  return (
    <div
      className={cn(
        // Con CardHeader o CardContent dentro, el relleno lo ponen ellos: sumado al de la tarjeta quedaban 44 px por
        // lado, y en el celular el contenido se angostaba casi 90 px
        'nc-card bg-bg-card border border-border rounded-card p-5 md:p-6 has-[>.nc-card-seccion]:p-0',
        // Se eleva al pasar el cursor; solo transform y sombra (V-0011)
        'transition-interactiva duration-base ease-smooth',
        'hover:-translate-y-1 hover:shadow-card motion-reduce:hover:translate-y-0',
        className
      )}
      {...props}
    >
      {children}
    </div>
  )
}

export function CardHeader({ className, children, ...props }: HTMLAttributes<HTMLDivElement>) {
  return (
    <div className={cn('nc-card-seccion flex flex-col space-y-1.5 p-6', className)} {...props}>
      {children}
    </div>
  )
}

/**
 * Título de la tarjeta. Por defecto es un `h3`; si la tarjeta va justo bajo el `h1` de la página, usa `nivel={2}`
 * para no saltar niveles de título (WCAG 1.3.1).
 */
export function CardTitle({
  className,
  children,
  nivel = 3,
  ...props
}: HTMLAttributes<HTMLHeadingElement> & { nivel?: 2 | 3 }) {
  const Etiqueta = nivel === 2 ? 'h2' : 'h3'
  return (
    <Etiqueta className={cn('text-2xl font-bold leading-none', className)} {...props}>
      {children}
    </Etiqueta>
  )
}

export function CardContent({ className, children, ...props }: HTMLAttributes<HTMLDivElement>) {
  return (
    <div className={cn('nc-card-seccion p-6 pt-0', className)} {...props}>
      {children}
    </div>
  )
}
