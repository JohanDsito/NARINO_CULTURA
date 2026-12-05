export type UserRole = 'artist' | 'buyer' | 'cultural_manager' | 'admin'
export type Role = UserRole
export type BackendRole = 'ARTISTA' | 'COMPRADOR' | 'GESTOR_CULTURAL' | 'ADMINISTRADOR'

const frontendToBackendRole: Record<UserRole, BackendRole> = {
  artist: 'ARTISTA',
  buyer: 'COMPRADOR',
  cultural_manager: 'GESTOR_CULTURAL',
  admin: 'ADMINISTRADOR',
}

const backendToFrontendRole: Record<BackendRole, UserRole> = {
  ARTISTA: 'artist',
  COMPRADOR: 'buyer',
  GESTOR_CULTURAL: 'cultural_manager',
  ADMINISTRADOR: 'admin',
}

export const mapRoleToBackendRole = (role: UserRole): BackendRole =>
  frontendToBackendRole[role]

export const normalizeUserRole = (role: string): UserRole => {
  if (role in backendToFrontendRole) return backendToFrontendRole[role as BackendRole]
  if (role in frontendToBackendRole) return role as UserRole
  return 'buyer'
}

export const normalizeUser = <T extends { role: string }>(
  user: T,
): Omit<T, 'role'> & { role: UserRole } => ({
  ...user,
  role: normalizeUserRole(user.role),
})

// Matches backend apps.users.models.User exactly.
export interface User {
  id: string            // UUID — backend uses UUIDField
  email: string
  first_name: string
  last_name: string
  role: UserRole
  avatar_url?: string   // URLField in backend (not "avatar")
  phone?: string
  is_verified: boolean
  // Contacto y redes de la cuenta (#512): opcionales; solo se publican con show_public_contact
  website_url?: string
  instagram_url?: string
  facebook_url?: string
  tiktok_url?: string
  youtube_url?: string
  show_public_contact?: boolean
  /** Dos subastas ganadas sin pagar (#508): no puede pujar hasta que un administrador lo habilite */
  bids_blocked?: boolean
  /** V-0037 (G): las versiones de la Política de privacidad y de los Términos que aceptó ('' si aún no) */
  privacy_policy_version?: string
  terms_version?: string
  /** V-0037 (G): debe aceptar las versiones vigentes antes de comprar, pujar o vender */
  legal_pending?: boolean
}

/** Redes de la cuenta (#512), en el orden en que se muestran. */
export const REDES_DE_LA_CUENTA = ['website_url', 'instagram_url', 'facebook_url', 'tiktok_url', 'youtube_url'] as const
export type RedDeLaCuenta = (typeof REDES_DE_LA_CUENTA)[number]

/**
 * Solo el gestor cultural y el artista publican su contacto y sus redes, así que solo a ellos se les piden (#518). El
 * comprador y el administrador no los guardan: el backend los rechaza.
 */
export const publicaContacto = (role: UserRole): boolean => role === 'artist' || role === 'cultural_manager'

export interface AuthTokens {
  access: string
  refresh: string
}

export interface LoginCredentials {
  email: string
  password: string
}

export interface RegisterData {
  email: string
  password: string
  first_name: string
  last_name: string
  role: string          // backend key (ARTISTA, COMPRADOR, etc.)
  phone?: string
  avatar_url?: string
  accept_privacy_policy: boolean   // el backend exige true: sin aceptar la política no crea la cuenta
  accept_terms: boolean            // V-0037 (G): la casilla aparte de los Términos y condiciones
}
