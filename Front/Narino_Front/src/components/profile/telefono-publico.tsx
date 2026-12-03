import { Phone } from 'lucide-react'

import type { ContactoPublico } from '@/types'

/** El teléfono que la persona publicó, con su enlace `tel:` (solo dígitos y el + inicial). */
export function TelefonoPublico({ contacto, hover }: { contacto: ContactoPublico | null | undefined; hover: string }) {
  if (!contacto?.phone) return null
  return (
    <p className="mb-5 font-body text-sm" aria-label="Contacto">
      <a href={`tel:${contacto.phone.replace(/[^\d+]/g, '')}`} className={`inline-flex items-center gap-1.5 text-text-secondary ${hover}`}>
        <Phone size={15} aria-hidden="true" /> {contacto.phone}
      </a>
    </p>
  )
}
