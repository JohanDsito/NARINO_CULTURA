import type { Role } from '@/types'

export const ROLE = {
  artist: 'artist',
  buyer: 'buyer',
  cultural_manager: 'cultural_manager',
  admin: 'admin',
} as const satisfies Record<string, Role>

/** Quien usa la plataforma: compra, puja, sigue y guarda favoritos. El administrador modera (V-0035). */
export const QUIEN_USA: readonly Role[] = [ROLE.artist, ROLE.buyer, ROLE.cultural_manager]

export const ANY_AUTH: readonly Role[] = [
  ROLE.artist,
  ROLE.buyer,
  ROLE.cultural_manager,
  ROLE.admin,
]

