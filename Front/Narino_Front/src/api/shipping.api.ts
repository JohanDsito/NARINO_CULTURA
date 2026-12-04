import axios from 'axios'

import axiosInstance from './axiosInstance'
import type {
  Address,
  AddressInput,
  DeliveryChoice,
  Divipola,
  MarkShippedInput,
  MissingSaleData,
  Order,
  Quote,
  SellerMissingData,
  Shipment,
  ShippingSettings,
} from '@/types'

// La entrega de las compras (V-0037): «Envíos» del artista, «Mis direcciones», la cotización y los pasos del envío.

/** Departamentos y municipios del DANE, ordenados por nombre. */
export async function getDivipola(): Promise<Divipola> {
  const { data } = await axiosInstance.get<Divipola>('/api/v1/shipping/divipola/')
  return data
}

/** «Envíos» del artista, o `null` si todavía no los configura (el backend responde 404). */
export async function getMyShippingSettings(): Promise<ShippingSettings | null> {
  try {
    const { data } = await axiosInstance.get<ShippingSettings>('/api/v1/artists/me/shipping/')
    return data
  } catch (error) {
    if (axios.isAxiosError(error) && error.response?.status === 404) return null
    throw error
  }
}

export async function saveMyShippingSettings(settings: ShippingSettings): Promise<ShippingSettings> {
  const { data } = await axiosInstance.put<ShippingSettings>('/api/v1/artists/me/shipping/', settings)
  return data
}

export async function getAddresses(): Promise<Address[]> {
  const { data } = await axiosInstance.get<Address[]>('/api/v1/shipping/addresses/')
  return data
}

export async function createAddress(address: AddressInput): Promise<Address> {
  const { data } = await axiosInstance.post<Address>('/api/v1/shipping/addresses/', address)
  return data
}

export async function updateAddress(id: string, address: Partial<AddressInput>): Promise<Address> {
  const { data } = await axiosInstance.patch<Address>(`/api/v1/shipping/addresses/${id}/`, address)
  return data
}

export async function deleteAddress(id: string): Promise<void> {
  await axiosInstance.delete(`/api/v1/shipping/addresses/${id}/`)
}

export interface QuoteInput {
  address_id?: string | null
  deliveries?: DeliveryChoice[]
}

/** Cotiza el carrito: las formas de entrega de cada artista para la dirección y, con todas elegidas, el total. */
export async function quoteCart(input: QuoteInput): Promise<Quote> {
  const { data } = await axiosInstance.post<Quote>('/api/v1/marketplace/quote/', input)
  return data
}

/** Cotiza la entrega de una orden por pagar: una subasta ganada o una compra de antes de la 1.15.0. */
export async function quoteOrder(orderId: string, input: QuoteInput): Promise<Quote> {
  const { data } = await axiosInstance.post<Quote>(`/api/v1/marketplace/orders/${orderId}/quote/`, input)
  return data
}

/** Fija la entrega de una orden por pagar con el total que vio el comprador (409 si cambió). */
export async function setOrderDelivery(
  orderId: string,
  input: { address_id: string | null; deliveries: DeliveryChoice[]; expected_total: string },
): Promise<Order> {
  const { data } = await axiosInstance.put<Order>(`/api/v1/marketplace/orders/${orderId}/delivery/`, input)
  return data
}

/** «Marcar como enviada»: con la foto del comprobante va en multipart. */
export async function markShipped(id: string, input: MarkShippedInput): Promise<Shipment> {
  const url = `/api/v1/shipping/shipments/${id}/ship/`
  const { proof_image: foto, ...datos } = input
  if (!foto) {
    const { data } = await axiosInstance.post<Shipment>(url, datos)
    return data
  }
  const form = new FormData()
  form.append('carrier', datos.carrier)
  form.append('tracking_number', datos.tracking_number)
  form.append('tracking_url', datos.tracking_url ?? '')
  form.append('proof_image', foto)
  const { data } = await axiosInstance.post<Shipment>(url, form, {
    headers: { 'Content-Type': 'multipart/form-data' },
  })
  return data
}

export async function markReady(id: string): Promise<Shipment> {
  const { data } = await axiosInstance.post<Shipment>(`/api/v1/shipping/shipments/${id}/ready/`)
  return data
}

export async function confirmWithCode(id: string, code: string): Promise<Shipment> {
  const { data } = await axiosInstance.post<Shipment>(`/api/v1/shipping/shipments/${id}/deliver/`, { code })
  return data
}

/** «Recibí mi obra». */
export async function confirmReceived(id: string): Promise<Shipment> {
  const { data } = await axiosInstance.post<Shipment>(`/api/v1/shipping/shipments/${id}/received/`)
  return data
}

/** Los artistas con obras a la venta a los que les faltan los datos de pago o los envíos (administrador). */
export async function getSellersMissingData(): Promise<SellerMissingData[]> {
  const { data } = await axiosInstance.get<SellerMissingData[]>('/api/v1/admin/sellers/missing-data/')
  return data
}

/** El total nuevo de un 409 «El total cambió…» del checkout o de la entrega, o null si el error es otro. */
export function changedTotal(error: unknown): string | null {
  if (!axios.isAxiosError(error) || error.response?.status !== 409) return null
  const total = (error.response.data as { total?: unknown } | undefined)?.total
  return typeof total === 'string' ? total : null
}

/** Lo que le falta al artista para vender (`missing` del backend), o null si el error es otro. */
export function missingSaleData(error: unknown): MissingSaleData[] | null {
  if (!axios.isAxiosError(error)) return null
  const missing = (error.response?.data as { missing?: unknown } | undefined)?.missing
  return Array.isArray(missing) ? (missing as MissingSaleData[]) : null
}
