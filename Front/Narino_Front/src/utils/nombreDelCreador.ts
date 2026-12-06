import type { QueryClient } from '@tanstack/react-query'

/**
 * Lo que muestra el nombre del creador: su perfil público, sus obras y las del catálogo. Se vuelve a pedir al cambiarlo
 * (5-dic): con lo guardado en caché, el perfil del creador seguía con el nombre anterior.
 */
export function refrescarNombreDelCreador(queryClient: QueryClient) {
  return Promise.all(
    [['artist-profile', 'me'], ['artist'], ['artists'], ['artworks'], ['artwork'], ['artist-artworks']].map((queryKey) =>
      queryClient.invalidateQueries({ queryKey }),
    ),
  )
}
