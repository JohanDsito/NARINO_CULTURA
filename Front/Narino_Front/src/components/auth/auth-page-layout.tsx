import type { ReactNode } from 'react'

import { BrandMark } from '@/components/layout/brand-mark'

/**
 * Esqueleto de las páginas de la cuenta (iniciar sesión, registro, recuperar la contraseña y verificar el correo),
 * igual al de la app (5-dic): en el centro, la marca con la serpentina, una línea pequeña en oro, el título grande (el
 * `h1` de la página) y su texto; debajo, la tarjeta con el formulario y, fuera de ella, los enlaces a otras páginas.
 */
export function AuthPageLayout({
  kicker,
  title,
  subtitle,
  cardTitle,
  description,
  footer,
  children,
}: {
  /** Línea pequeña sobre el título («El alma del Carnaval»). */
  kicker: string
  title: string
  /** Texto corto debajo del título. */
  subtitle?: string
  /** Título dentro de la tarjeta («Iniciar sesión»). */
  cardTitle?: string
  /** Texto corto debajo del título de la tarjeta. */
  description?: string
  /** Enlaces debajo de la tarjeta («¿Aún no tienes cuenta? Regístrate»). */
  footer?: ReactNode
  children: ReactNode
}) {
  return (
    <div className="flex min-h-screen justify-center px-5 pb-12 pt-24">
      <div className="flex w-full max-w-[480px] flex-col items-center">
        <div className="rounded-[18px] shadow-[0_10px_30px_-8px_rgba(225,29,116,0.45)]">
          <BrandMark size={60} />
        </div>
        <div className="nc-serpentina mt-3.5 h-1.5 w-[72px] rounded-full" aria-hidden></div>

        <p className="nc-eyebrow mt-6 text-center text-oro">{kicker}</p>
        <h1 className="mt-2.5 text-center font-display text-[30px] font-black leading-[1.1] text-text-primary">{title}</h1>
        {subtitle ? <p className="mt-2.5 text-center text-[15px] text-text-secondary">{subtitle}</p> : null}

        <div className="nc-card mt-7 w-full rounded-card border border-border bg-bg-card px-5 pb-6 pt-6 shadow-card sm:px-7">
          {cardTitle ? <h2 className="font-display text-xl font-semibold text-text-primary">{cardTitle}</h2> : null}
          {description ? <p className="mt-1.5 text-sm text-text-secondary">{description}</p> : null}
          <div className={cardTitle || description ? 'mt-5' : undefined}>{children}</div>
        </div>

        {footer ? <div className="mt-5 space-y-3 text-center">{footer}</div> : null}
      </div>
    </div>
  )
}
