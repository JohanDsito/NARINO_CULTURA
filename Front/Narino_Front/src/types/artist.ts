// Matches backend apps.artists.models.ArtistProfile exactly.
import type { ContactoPublico } from './contacto'
/** Colaborador de un taller (RF41); `artist` es su perfil, si lo tiene y es público. */
export interface WorkshopMember {
  name: string
  trade: string
  artist: { slug: string; artistic_name: string } | null
}

export interface ArtistProfile {
  id: string
  user_id: string
  slug: string
  artistic_name: string
  bio: string
  trajectory: string
  discipline: string | null
  city: string
  /** RF41: `INDIVIDUAL` o `TALLER`; un taller lista a sus colaboradores en `members`. */
  profile_type: string
  /** RF44, V-0035: el teléfono y los enlaces de su cuenta, si los publicó; nunca un correo. */
  contact: ContactoPublico | null
  /** RF42: oficios y servicios adicionales, en su orden. */
  services: string[]
  members: WorkshopMember[]
  /** RF43: respaldo de Corpocarnaval; solo lo cambia un administrador. */
  is_endorsed: boolean
  endorsed_at: string | null
  followers_count: number
  is_public: boolean
  profile_image_url?: string
  created_at: string
  updated_at: string
  is_following?: boolean // annotated by backend or derived from follow endpoint
  /** Slug de su perfil de músico, si también hace música; vacío si no. */
  musician_slug?: string
}
