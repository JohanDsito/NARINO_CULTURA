import { queryOptions } from '@tanstack/react-query'

import { getPendingArtworks, getPendingEvents } from '@/api/admin.api'
import { getAuctions } from '@/api/auctions.api'
import type { Auction } from '@/types'

const CADA_30_S = 30_000

/** Las colas de moderación del panel. El menú, el resumen y cada sección comparten la misma consulta (y su caché). */
export const obrasPendientes = queryOptions({
  queryKey: ['admin-pending-artworks'],
  queryFn: () => getPendingArtworks(),
  staleTime: 0,
  refetchInterval: CADA_30_S,
})

export const eventosPendientes = queryOptions({
  queryKey: ['admin-pending-events'],
  queryFn: () => getPendingEvents(),
  staleTime: 0,
  refetchInterval: CADA_30_S,
})

export const subastasPendientes = queryOptions({
  queryKey: ['admin-pending-auctions'],
  queryFn: async (): Promise<Auction[]> => {
    const data = await getAuctions({ status: 'PENDIENTE' })
    return Array.isArray(data) ? data : data.results
  },
  staleTime: 0,
  refetchInterval: CADA_30_S,
})
