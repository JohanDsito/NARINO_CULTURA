import axiosInstance from './axiosInstance'
import type {
  AdminClaim,
  AdminClaimDetail,
  ClaimStatus,
  OpenClaimInput,
  PaginatedResponse,
  RefundAccount,
  RefundMethod,
  ResolveClaimInput,
  Shipment,
} from '@/types'

// «Tengo un problema» (V-0037, F, RF46): el comprador abre un reclamo, el artista lo responde y la administración lo
// decide y reembolsa. Cada paso del comprador o del artista responde el envío actualizado, como lo ve quien lo dio.

/** «Tengo un problema»: con fotos va en multipart. */
export async function openClaim(shipmentId: string, input: OpenClaimInput): Promise<Shipment> {
  const form = new FormData()
  form.append('reason', input.reason)
  form.append('description', input.description)
  for (const foto of input.photos) form.append('photos', foto)
  const { data } = await axiosInstance.post<Shipment>(`/api/v1/shipping/shipments/${shipmentId}/claim/`, form, {
    headers: { 'Content-Type': 'multipart/form-data' },
  })
  return data
}

/** El artista acepta que el comprador cancele antes del despacho. */
export async function acceptCancel(claimId: string): Promise<Shipment> {
  const { data } = await axiosInstance.post<Shipment>(`/api/v1/shipping/claims/${claimId}/accept-cancel/`)
  return data
}

/** La versión del artista: texto, fotos o los dos. Volver a responder la reemplaza. */
export async function respondClaim(claimId: string, input: { response: string; photos: File[] }): Promise<Shipment> {
  const form = new FormData()
  form.append('response', input.response)
  for (const foto of input.photos) form.append('photos', foto)
  const { data } = await axiosInstance.post<Shipment>(`/api/v1/shipping/claims/${claimId}/artist-response/`, form, {
    headers: { 'Content-Type': 'multipart/form-data' },
  })
  return data
}

/** El artista escribe a dónde le devuelven la obra del retracto. */
export async function setReturnAddress(claimId: string, address: string): Promise<Shipment> {
  const { data } = await axiosInstance.post<Shipment>(`/api/v1/shipping/claims/${claimId}/return-address/`, { address })
  return data
}

/** «Recibí la devolución». */
export async function confirmReturnReceived(claimId: string): Promise<Shipment> {
  const { data } = await axiosInstance.post<Shipment>(`/api/v1/shipping/claims/${claimId}/return-received/`)
  return data
}

/** El comprador escribe la cuenta donde recibe el reembolso por transferencia. */
export async function sendRefundAccount(claimId: string, account: RefundAccount): Promise<Shipment> {
  const { data } = await axiosInstance.post<Shipment>(`/api/v1/shipping/claims/${claimId}/refund-account/`, account)
  return data
}

// ---- Panel «Reclamos» (administración) ----

export async function getAdminClaims(status?: ClaimStatus): Promise<PaginatedResponse<AdminClaim>> {
  const { data } = await axiosInstance.get<PaginatedResponse<AdminClaim>>('/api/v1/admin/claims/', {
    params: status ? { status } : undefined,
  })
  return data
}

export async function getAdminClaim(id: string): Promise<AdminClaimDetail> {
  const { data } = await axiosInstance.get<AdminClaimDetail>(`/api/v1/admin/claims/${id}/`)
  return data
}

export async function resolveClaim(id: string, input: ResolveClaimInput): Promise<AdminClaimDetail> {
  const { data } = await axiosInstance.post<AdminClaimDetail>(`/api/v1/admin/claims/${id}/resolve/`, input)
  return data
}

/** El medio de pago no permite devolverlo por Wompi: se le pide al comprador la cuenta. */
export async function requestRefundAccount(id: string): Promise<AdminClaimDetail> {
  const { data } = await axiosInstance.post<AdminClaimDetail>(`/api/v1/admin/claims/${id}/request-account/`)
  return data
}

export async function registerRefund(
  id: string,
  input: { refund_method: RefundMethod; refund_reference: string },
): Promise<AdminClaimDetail> {
  const { data } = await axiosInstance.post<AdminClaimDetail>(`/api/v1/admin/claims/${id}/refund/`, input)
  return data
}
