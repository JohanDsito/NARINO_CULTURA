import { Link } from 'react-router-dom'
import { Mail, Phone, Users } from 'lucide-react'

import { ROUTES } from '@/constants/routes'
import type { ArtistProfile } from '@/types'

/** `tel:` solo con dígitos y el + inicial, como lo marcan los teléfonos. */
function telHref(phone: string) {
  return `tel:${phone.replace(/[^\d+]/g, '')}`
}

/** Contacto profesional del perfil (RF44): correo y teléfono, cada uno con su enlace. */
export function ArtistContact({ email, phone }: { email: string; phone: string }) {
  if (!email && !phone) return null
  return (
    <div className="mb-5 flex flex-wrap gap-x-6 gap-y-2 font-body text-sm" aria-label="Contacto profesional">
      {email && (
        <a href={`mailto:${email}`} className="inline-flex items-center gap-1.5 text-text-secondary hover:text-magenta">
          <Mail size={15} /> {email}
        </a>
      )}
      {phone && (
        <a href={telHref(phone)} className="inline-flex items-center gap-1.5 text-text-secondary hover:text-magenta">
          <Phone size={15} /> {phone}
        </a>
      )}
    </div>
  )
}

/** Oficios y servicios del creador (RF42), como etiquetas. */
export function ArtistServices({ services }: { services: string[] }) {
  if (services.length === 0) return null
  return (
    <ul className="mb-5 flex flex-wrap gap-2" aria-label="Oficios y servicios">
      {services.map((service) => (
        <li key={service} className="rounded-full bg-magenta-tint px-3 py-1 font-body text-[13px] text-magenta">
          {service}
        </li>
      ))}
    </ul>
  )
}

/** Colaboradores de un taller (RF41); el nombre enlaza al perfil del colaborador si lo tiene. */
export function WorkshopMembersList({ members }: { members: ArtistProfile['members'] }) {
  if (members.length === 0) return null
  return (
    <section className="mb-12">
      <h2 className="mb-4 flex items-center gap-2 font-display text-[22px] font-bold text-text-primary">
        <Users size={20} /> Colaboradores del taller
      </h2>
      <ul className="grid gap-3 sm:grid-cols-2 lg:grid-cols-3">
        {members.map((member, index) => (
          <li key={`${member.name}-${index}`} className="rounded-card border border-border bg-bg-card p-4">
            {member.artist ? (
              <Link to={ROUTES.ARTIST_DETAIL(member.artist.slug)} className="font-semibold text-magenta hover:underline">
                {member.name}
              </Link>
            ) : (
              <p className="font-semibold text-text-primary">{member.name}</p>
            )}
            <p className="text-sm text-text-muted">{member.trade}</p>
          </li>
        ))}
      </ul>
    </section>
  )
}
