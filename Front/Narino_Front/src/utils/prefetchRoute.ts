import type { QueryClient } from '@tanstack/react-query'

import { getArtworkById } from '@/api/artworks.api'

const ARTWORK_DETAIL = /^\/artworks\/([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})\/?$/i

/**
 * Si la página se abre directamente en el detalle de una obra, la pide a la API mientras se descarga el código de la
 * página, en vez de esperar a que se dibuje: la foto principal (el LCP) empieza antes. Usa la misma clave de
 * React Query que ArtworkDetailPage, así que la página encuentra los datos en la caché.
 */
export function prefetchCurrentRoute(queryClient: QueryClient, pathname: string) {
  const match = ARTWORK_DETAIL.exec(pathname)
  if (!match) return
  const id = match[1]
  // prefetchQuery nunca lanza: si la API falla, la página vuelve a pedir la obra al montarse
  void queryClient.prefetchQuery({ queryKey: ['artwork', id], queryFn: () => getArtworkById(id) })
}
