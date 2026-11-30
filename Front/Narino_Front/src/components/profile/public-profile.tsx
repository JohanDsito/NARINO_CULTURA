import type { ReactNode } from 'react'

/** Un enlace a una red social o al sitio web del perfil público. */
export interface SocialLink {
  href: string
  label: string
  icon: ReactNode
  /** Clase de color al pasar el mouse (el de la red). */
  hover: string
  /** Algo más después del nombre, como el ícono de enlace externo. */
  extra?: ReactNode
}

/**
 * Enlaces a redes del perfil público de un artista o un músico. Recibe la lista con los que no existen como
 * `false`, `''` o `null` y los filtra aquí; si no queda ninguno no muestra nada.
 */
export function SocialLinks({ links }: { links: (SocialLink | false | '' | null | undefined)[] }) {
  const visible = links.filter((l): l is SocialLink => Boolean(l))
  if (visible.length === 0) return null
  return (
    <div className="flex flex-wrap gap-x-5 gap-y-2.5 mb-6">
      {visible.map((link) => (
        <a
          key={link.href}
          href={link.href}
          target="_blank"
          rel="noopener noreferrer"
          className={`flex items-center gap-1.5 no-underline text-text-secondary font-body text-[13px] transition-colors ${link.hover}`}
        >
          {link.icon}
          {link.label}
          {link.extra}
        </a>
      ))}
    </div>
  )
}

/** Cifra grande con su etiqueta ("Seguidores", "Obras"), en el color de la sección del perfil. */
export function ProfileStat({ value, label, colorClass }: { value: number; label: string; colorClass: string }) {
  return (
    <div>
      <p className={`font-display font-bold ${colorClass} leading-none`} style={{ fontSize: '2rem' }}>
        {value}
      </p>
      <p className="font-body text-text-muted text-[11px] mt-0.5 uppercase tracking-wide">{label}</p>
    </div>
  )
}
