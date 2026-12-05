import axios from 'axios'

import axiosInstance from './axiosInstance'

/** Estado de una liquidación (`Payout.Status` del backend). V-0037: nace RETENIDA; PENDIENTE es «Por pagar». */
export type PayoutStatus = 'RETENIDA' | 'PENDIENTE' | 'PAGADA' | 'ANULADA'

/** Una liquidación: lo que la plataforma le debe a un artista por una orden pagada (#480). */
export interface Payout {
  id: string
  order_id: string
  order_reference: string
  order_type: 'COMPRA_DIRECTA' | 'SUBASTA'
  artworks: string[]
  gross_amount: string
  commission_percent: string
  commission_amount: string
  /** El envío que pagó el comprador: va completo al artista, ya sumado en `net_amount` (V-0037) */
  shipping_amount: string
  net_amount: string
  status: PayoutStatus
  status_display: string
  /** Cuándo se libera una retenida: vacía mientras la obra no se entrega */
  release_at: string | null
  /** Por qué sigue retenida, en palabras del artista; vacío si no lo está */
  hold_reason: string
  paid_at: string | null
  transfer_reference: string
  created_at: string
}

/** Datos de pago del artista, completos: solo él (en su formulario) y un administrador los ven. */
export interface PayoutAccount {
  holder_name: string
  document_type: 'CC' | 'CE' | 'NIT' | 'PASAPORTE'
  document_number: string
  method: 'BANCO' | 'NEQUI'
  bank_name: string
  account_type: '' | 'AHORROS' | 'CORRIENTE'
  account_number: string
  nequi_phone: string
}

/** Lo que se muestra fuera del formulario: la cuenta, enmascarada («•••• 1234»). */
export interface MaskedPayoutAccount {
  holder_name: string
  method: 'BANCO' | 'NEQUI'
  bank_name: string
  account: string
}

interface Totales {
  held_total: string
  pending_total: string
  paid_total: string
}

export interface MyPayouts extends Totales {
  payout_account: MaskedPayoutAccount | null
  results: Payout[]
}

export interface AdminPayout extends Payout {
  artist: { id: string | null; name: string; email: string }
  payout_account: PayoutAccount | null
  registered_at: string | null
}

export interface AdminPayouts extends Totales {
  results: AdminPayout[]
}

/** «Mis pagos» del artista. */
export async function getMyPayouts(): Promise<MyPayouts> {
  const { data } = await axiosInstance.get<MyPayouts>('/api/v1/payouts/me/')
  return data
}

/** Datos de pago del artista, o `null` si todavía no los registra (el backend responde 404). */
export async function getMyPayoutAccount(): Promise<PayoutAccount | null> {
  try {
    const { data } = await axiosInstance.get<PayoutAccount>('/api/v1/artists/me/payout-account/')
    return data
  } catch (error) {
    if (axios.isAxiosError(error) && error.response?.status === 404) return null
    throw error
  }
}

export async function saveMyPayoutAccount(account: PayoutAccount): Promise<PayoutAccount> {
  const { data } = await axiosInstance.put<PayoutAccount>('/api/v1/artists/me/payout-account/', account)
  return data
}

/** «Pagos a artistas»: todas, o solo las de un estado. */
export async function getAdminPayouts(status?: PayoutStatus): Promise<AdminPayouts> {
  const { data } = await axiosInstance.get<AdminPayouts>('/api/v1/admin/payouts/', {
    params: status ? { status } : undefined,
  })
  return data
}

export async function markPayoutPaid(
  id: string,
  datos: { paid_at: string; transfer_reference: string },
): Promise<AdminPayout> {
  const { data } = await axiosInstance.post<AdminPayout>(`/api/v1/admin/payouts/${id}/mark-paid/`, datos)
  return data
}
