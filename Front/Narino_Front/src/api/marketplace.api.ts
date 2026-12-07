import axios from 'axios'
import { listFrom } from './paginated'

import axiosInstance from './axiosInstance'
import type { DeliveryChoice, Order, PaginatedResponse, Sale } from '@/types'

// ─── Cart ─────────────────────────────────────────────────────────────────────
// Backend: GET /api/v1/marketplace/cart/ → { id, user, items: [], created_at, updated_at }
export interface ServerCartItem {
  id: string
  artwork: string           // Artwork UUID FK
  artwork_title?: string
  artwork_price?: string
  artwork_status?: string
  artwork_image_url?: string
  artist_name?: string
  artist_slug?: string
  created_at: string
}

export interface ServerCart {
  id: string
  user: string
  items: ServerCartItem[]
  created_at: string
  updated_at: string
}

export async function getServerCart(): Promise<ServerCart> {
  const { data } = await axiosInstance.get<ServerCart>('/api/v1/marketplace/cart/')
  return data
}

// Backend: POST /api/v1/marketplace/cart/items/ with { artwork_id }
// No quantity — backend enforces one unit per artwork
export async function addCartItem(artworkId: string): Promise<{ detail: string }> {
  const { data } = await axiosInstance.post<{ detail: string }>(
    '/api/v1/marketplace/cart/items/',
    { artwork_id: artworkId },
  )
  return data
}

// Backend: DELETE /api/v1/marketplace/cart/items/ with body { artwork_id }
export async function removeCartItem(artworkId: string): Promise<{ detail: string }> {
  const { data } = await axiosInstance.delete<{ detail: string }>(
    '/api/v1/marketplace/cart/items/',
    { data: { artwork_id: artworkId } },
  )
  return data
}

// ─── Favorites ────────────────────────────────────────────────────────────────
/** Fila de favoritos: la obra resumida, no un Artwork completo. */
export interface FavoriteItem {
  id: string
  artwork_id: string
  title: string
  artwork_price: string
  artwork_status?: string
  artwork_image_url: string
  artist_name?: string
  artist_slug?: string
  created_at?: string
}

export async function getFavorites(): Promise<FavoriteItem[]> {
  const { data } = await axiosInstance.get<FavoriteItem[] | { results: FavoriteItem[] }>(
    '/api/v1/marketplace/favorites/',
  )
  return listFrom(data)
}

export async function addFavorite(artworkId: string): Promise<{ detail: string }> {
  const { data } = await axiosInstance.post<{ detail: string }>(
    '/api/v1/marketplace/favorites/',
    { artwork_id: artworkId },
  )
  return data
}

export async function removeFavorite(artworkId: string): Promise<{ detail: string }> {
  const { data } = await axiosInstance.delete<{ detail: string }>(
    '/api/v1/marketplace/favorites/',
    { data: { artwork_id: artworkId } },
  )
  return data
}

// ─── Checkout ─────────────────────────────────────────────────────────────────
/**
 * Compra el carrito con la entrega elegida para cada artista y el total que vio el comprador (V-0037). Si el total
 * cambió desde la cotización, el backend responde 409 con el nuevo (`changedTotal`).
 */
export async function checkout(input: {
  address_id: string | null
  deliveries: DeliveryChoice[]
  expected_total: string
}): Promise<{ order_id: string; total_amount: string }> {
  const { data } = await axiosInstance.post<{ order_id: string; total_amount: string }>(
    '/api/v1/marketplace/checkout/',
    { order_type: 'COMPRA_DIRECTA', ...input },
  )
  return data
}

// ─── Orders & Sales ───────────────────────────────────────────────────────────
/** HU-24: los filtros de «Mis pedidos». Las fechas van como AAAA-MM-DD y el backend incluye los dos días. */
export interface OrderFilters {
  status?: string
  date_from?: string
  date_to?: string
}

export async function getOrders(filters: OrderFilters = {}): Promise<Order[]> {
  // page_size máximo del backend: antes solo llegaban los 20 pedidos más recientes
  const params: Record<string, string | number> = { page_size: 100 }
  for (const [campo, valor] of Object.entries(filters)) if (valor) params[campo] = valor
  const { data } = await axiosInstance.get<Order[] | PaginatedResponse<Order>>('/api/v1/marketplace/orders/', { params })
  return listFrom(data)
}

/**
 * Una orden del comprador autenticado (el administrador ve cualquiera), o `null` si no existe o no es suya: el
 * backend responde 404 en los dos casos.
 */
export async function getOrder(id: string): Promise<Order | null> {
  try {
    const { data } = await axiosInstance.get<Order>(`/api/v1/marketplace/orders/${id}/`)
    return data
  } catch (error) {
    if (axios.isAxiosError(error) && error.response?.status === 404) return null
    throw error
  }
}

/** «No me interesa» (#508): el segundo postor rechaza la obra de subasta que se le ofreció. */
export async function declineAuctionOffer(orderId: string): Promise<Order> {
  const { data } = await axiosInstance.post<Order>(`/api/v1/marketplace/orders/${orderId}/decline-offer/`)
  return data
}

export async function getSales(): Promise<Sale[]> {
  const { data } = await axiosInstance.get<Sale[] | PaginatedResponse<Sale>>(
    '/api/v1/marketplace/sales/',
  )
  return listFrom(data)
}
