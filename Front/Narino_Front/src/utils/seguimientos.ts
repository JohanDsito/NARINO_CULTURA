import type { QueryClient } from '@tanstack/react-query'

/**
 * Lo que hay que volver a pedir después de seguir o dejar de seguir a alguien (V-0032). El perfil de artista y el de
 * músico de una persona se siguen juntos en el servidor, así que se refrescan los dos tipos de perfil, los directorios
 * (contadores) y las listas de seguidores y de seguidos de los paneles.
 */
const CLAVES_DE_SEGUIMIENTO = [
  'artist',
  'musician',
  'artists',
  'musicians',
  'artist-followers',
  'musician-followers',
  'artist-following',
  'musician-following',
] as const

export function refrescarSeguimientos(queryClient: QueryClient) {
  for (const clave of CLAVES_DE_SEGUIMIENTO) void queryClient.invalidateQueries({ queryKey: [clave] })
}

/** El perfil con el estado que respondió el servidor y su contador ajustado, sin esperar a la recarga. */
export function conSeguimiento<T extends { is_following?: boolean; followers_count: number }>(perfil: T, sigue: boolean): T {
  const antes = Boolean(perfil.is_following)
  const cambio = sigue === antes ? 0 : sigue ? 1 : -1
  return { ...perfil, is_following: sigue, followers_count: Math.max(0, perfil.followers_count + cambio) }
}
