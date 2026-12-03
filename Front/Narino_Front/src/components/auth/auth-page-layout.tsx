import type { ReactNode } from 'react'
import { Link } from 'react-router-dom'

import { BrandMark } from '@/components/layout/brand-mark'
import { Button } from '@/components/ui/button'
import { cn } from '@/utils'

/** La bienvenida del login, que repiten las páginas de recuperar la contraseña y verificar el correo. */
const BIENVENIDA_LOGIN = {
  intro: 'Nariño Cultura es la plataforma para impulsar el ecosistema artístico como artista en la ciudad de Pasto.',
  cta: { label: 'Explorar obras', to: '/artworks' },
} as const

/**
 * Esqueleto de las páginas de la cuenta (iniciar sesión, registro, recuperar la contraseña y verificar el correo): a
 * la izquierda la bienvenida con la marca, un texto y un botón para explorar; a la derecha la tarjeta con el título
 * (el `h1` de la página), la descripción, el formulario y los enlaces de abajo.
 */
export function AuthPageLayout({
  intro = BIENVENIDA_LOGIN.intro,
  cta = BIENVENIDA_LOGIN.cta,
  title,
  description,
  footer,
  scrollable = false,
  children,
}: {
  intro?: string
  cta?: { label: string; to: string }
  title: string
  /** Texto corto debajo del título. */
  description?: string
  /** Enlaces debajo del formulario ("¿No tienes cuenta?…"). */
  footer: ReactNode
  /** El formulario largo (registro) necesita desplazarse dentro de su columna. */
  scrollable?: boolean
  children: ReactNode
}) {
  return (
    <div className="min-h-screen flex pt-16">
      <div className="hidden lg:flex lg:w-1/2 flex-col justify-center px-16 py-20">
        <div className="flex items-center gap-3 mb-16">
          <BrandMark size={48} />
          <p className="font-display text-3xl font-extrabold text-text-primary">Nariño Cultura</p>
        </div>

        <div className="space-y-8 max-w-lg">
          <div>
            <h2 className="text-6xl font-display font-extrabold text-text-primary mb-6">Te damos la bienvenida</h2>
            <div className="nc-serpentina h-1.5 w-24 rounded-full" aria-hidden></div>
          </div>

          <p className="text-lg text-text-secondary leading-relaxed">{intro}</p>

          {/* Sin aria-label: el nombre accesible es el texto visible (WCAG 2.5.3) */}
          <Button asChild className="w-fit text-base py-3 px-6">
            <Link to={cta.to}>{cta.label}</Link>
          </Button>
        </div>
      </div>

      <div className={cn('w-full lg:w-1/2 flex items-center justify-center px-6 py-12', scrollable && 'overflow-auto')}>
        <div className="w-full max-w-md">
          <div className="nc-card rounded-card p-8 shadow-card border border-border bg-bg-card">
            <h1 className={cn('text-3xl font-extrabold text-center text-text-primary', description ? 'mb-3' : 'mb-8')}>{title}</h1>
            {description ? <p className="mb-8 text-center text-sm text-text-secondary">{description}</p> : null}
            {children}
            <div className="mt-6 pt-6 border-t border-border text-center space-y-4">{footer}</div>
          </div>
        </div>
      </div>
    </div>
  )
}
