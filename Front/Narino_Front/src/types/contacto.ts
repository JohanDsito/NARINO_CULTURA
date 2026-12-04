/**
 * El contacto público de una persona (#512, V-0035): el teléfono y los enlaces de su cuenta que decidió publicar con
 * «Mostrar mi contacto y mis enlaces en público». Lo devuelven el perfil de artista, el de músico y el organizador de
 * un evento; `null` si no autorizó o no hay nada. Nunca trae un correo.
 */
export interface ContactoPublico {
  website_url: string
  instagram_url: string
  facebook_url: string
  tiktok_url: string
  youtube_url: string
  phone: string
}
