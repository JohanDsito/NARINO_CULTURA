import type { ReactNode } from 'react'
import { Globe, Phone } from 'lucide-react'
import { FaFacebook, FaInstagram, FaTiktok, FaYoutube } from 'react-icons/fa'

import type { Event, OrganizerContact } from '@/api/events.api'
import { TEXTOS_PERFIL } from '@/constants/textos-perfil'
import { isHttpUrl } from '@/utils/safeUrl'

const REDES: { campo: keyof Omit<OrganizerContact, 'phone'>; nombre: string; icono: ReactNode }[] = [
  { campo: 'website_url', nombre: TEXTOS_PERFIL.sitioWeb, icono: <Globe size={15} aria-hidden="true" /> },
  { campo: 'instagram_url', nombre: 'Instagram', icono: <FaInstagram size={15} aria-hidden="true" /> },
  { campo: 'facebook_url', nombre: 'Facebook', icono: <FaFacebook size={15} aria-hidden="true" /> },
  { campo: 'tiktok_url', nombre: 'TikTok', icono: <FaTiktok size={15} aria-hidden="true" /> },
  { campo: 'youtube_url', nombre: 'YouTube', icono: <FaYoutube size={15} aria-hidden="true" /> },
]

const enlace =
  'inline-flex min-h-11 items-center gap-1.5 rounded-btn px-2 font-body text-sm font-medium text-azul no-underline hover:bg-azul-tint'

/**
 * «Organiza: nombre» con los enlaces y el teléfono que el organizador decidió publicar (#512). El backend solo los
 * manda si el interruptor está encendido (o si vienen de su perfil artístico, que ya es público).
 */
export function OrganizerContactBlock({ organizer }: { organizer: Event['organizer'] }) {
  const nombre = `${organizer.first_name} ${organizer.last_name}`.trim()
  const contacto = organizer.contact
  // Solo enlaces http(s): nada de javascript: ni data: en un href
  const redes = contacto ? REDES.filter(({ campo }) => isHttpUrl(contacto[campo])) : []

  return (
    <div className="border-t border-border pt-4">
      <p className="font-body text-sm text-text-primary">
        <span className="font-semibold">{TEXTOS_PERFIL.organiza}:</span> {nombre}
      </p>
      {(redes.length > 0 || contacto?.phone) && (
        <ul className="mt-2 flex flex-wrap gap-1" aria-label={`Contacto de ${nombre}`}>
          {redes.map(({ campo, nombre: red, icono }) => (
            <li key={campo}>
              <a href={contacto![campo]} target="_blank" rel="noopener noreferrer" className={enlace}>
                {icono}
                {red}
              </a>
            </li>
          ))}
          {contacto?.phone && (
            <li>
              <a href={`tel:${contacto.phone.replace(/[^\d+]/g, '')}`} className={enlace}>
                <Phone size={15} aria-hidden="true" />
                {contacto.phone}
              </a>
            </li>
          )}
        </ul>
      )}
    </div>
  )
}
