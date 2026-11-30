import axiosInstance from './axiosInstance'
import { listFrom } from './paginated'
import type {
  Auction,
  AuctionCreatePayload,
  AuctionStatus,
  AuctionUpdatePayload,
  BidHistoryItem,
  PaginatedResponse,
} from '@/types'

export interface GetAuctionsParams {
  status?: AuctionStatus
  page?: number
  page_size?: number
  /** Solo las subastas que abrió la persona (`?mine=true`). */
  mine?: boolean
  /** Solo las subastas en las que pujó, gane o no (`?participating=true`). */
  participating?: boolean
}

export async function getAuctions(
  params?: GetAuctionsParams,
): Promise<PaginatedResponse<Auction> | Auction[]> {
  const { mine, participating, ...rest } = params ?? {}
  const { data } = await axiosInstance.get<PaginatedResponse<Auction> | Auction[]>(
    '/api/v1/auctions/',
    {
      params: {
        ...rest,
        ...(mine && { mine: 'true' }),
        ...(participating && { participating: 'true' }),
      },
    },
  )
  return data
}

export async function getAuctionById(id: string | number): Promise<Auction> {
  const { data } = await axiosInstance.get<Auction>(`/api/v1/auctions/${id}/`)
  return data
}

/** Abre una subasta: el backend la deja PENDIENTE hasta que un administrador la apruebe. */
export async function createAuction(payload: AuctionCreatePayload): Promise<Auction> {
  const { data } = await axiosInstance.post<Auction>('/api/v1/auctions/', payload)
  return data
}

/** Edita una subasta PENDIENTE del vendedor. */
export async function updateAuction(
  id: string | number,
  payload: AuctionUpdatePayload,
): Promise<Auction> {
  const { data } = await axiosInstance.patch<Auction>(`/api/v1/auctions/${id}/`, payload)
  return data
}

/** Cancela (borra) una subasta PENDIENTE del vendedor; la obra sigue disponible. */
export async function deleteAuction(id: string | number): Promise<void> {
  await axiosInstance.delete(`/api/v1/auctions/${id}/`)
}

/** Historial de pujas, de la más reciente a la más antigua. */
export async function getAuctionBids(id: string | number): Promise<BidHistoryItem[]> {
  const { data } = await axiosInstance.get<PaginatedResponse<BidHistoryItem> | BidHistoryItem[]>(
    `/api/v1/auctions/${id}/bids/`,
  )
  return listFrom(data)
}

export async function placeBid(
  auctionId: string | number,
  amount: number,
): Promise<{ detail: string; bid_id: string }> {
  const { data } = await axiosInstance.post<{ detail: string; bid_id: string }>(
    `/api/v1/auctions/${auctionId}/bid/`,
    { amount },
  )
  return data
}

export async function closeAuction(auctionId: string | number): Promise<{ detail: string }> {
  const { data } = await axiosInstance.post<{ detail: string }>(
    `/api/v1/auctions/${auctionId}/close/`,
  )
  return data
}
