import { ExternalLink, Globe } from 'lucide-react'
import { FaFacebook, FaInstagram, FaTiktok, FaYoutube } from 'react-icons/fa'

import type { SocialLink } from '@/components/profile/public-profile'
import { TEXTOS_PERFIL } from '@/constants/textos-perfil'
import type { ContactoPublico } from '@/types'

/**
 * Los enlaces que la persona publicó desde su cuenta (V-0035), con el ícono y el color de cada red. Sin `contact`, que
 * es cuando no encendió el interruptor, no hay ninguno.
 */
export function enlacesDeContacto(contacto: ContactoPublico | null | undefined, hoverWeb: string): SocialLink[] {
  if (!contacto) return []
  const enlaces: (SocialLink | false)[] = [
    Boolean(contacto.instagram_url) && {
      href: contacto.instagram_url,
      label: 'Instagram',
      icon: <FaInstagram size={15} />,
      hover: 'hover:text-[#E1306C]',
    },
    Boolean(contacto.facebook_url) && {
      href: contacto.facebook_url,
      label: 'Facebook',
      icon: <FaFacebook size={15} />,
      hover: 'hover:text-[#1877F2]',
    },
    Boolean(contacto.tiktok_url) && {
      href: contacto.tiktok_url,
      label: 'TikTok',
      icon: <FaTiktok size={15} />,
      hover: 'hover:text-text-primary',
    },
    Boolean(contacto.youtube_url) && {
      href: contacto.youtube_url,
      label: 'YouTube',
      icon: <FaYoutube size={15} />,
      hover: 'hover:text-[#FF0000]',
    },
    Boolean(contacto.website_url) && {
      href: contacto.website_url,
      label: TEXTOS_PERFIL.sitioWeb,
      icon: <Globe size={15} />,
      hover: hoverWeb,
      extra: <ExternalLink size={11} className="opacity-60" />,
    },
  ]
  return enlaces.filter((e): e is SocialLink => Boolean(e))
}
