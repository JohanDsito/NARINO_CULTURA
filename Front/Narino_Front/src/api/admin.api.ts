import axios from 'axios'

import axiosInstance from './axiosInstance'
import { listFrom } from './paginated'
import {
  mapRoleToBackendRole,
  normalizeUser,
  type Artwork,
  type PaginatedResponse,
  type RefundReason,
  type TransactionStatus,
  type User,
  type UserRole,
} from '@/types'
import type { AuditAction } from '@/constants/auditoria'
import type { Event } from './events.api'

export interface AdminMetrics {
  total_users: number
  total_artworks: number
  total_transactions: number
  new_users_last_30_days: number
  revenue_last_30_days: string           // el backend lo envía como texto
}

export interface AdminUserListItem extends User {
  is_active: boolean
  /** Subastas ganadas que vencieron sin pagar (#508); a las 2 se bloquean sus pujas */
  unpaid_auction_wins: number
}

/** Fila de `GET /admin/artworks/pending/` (la vista no usa ArtworkSerializer). */
export interface PendingArtwork {
  id: string
  title: string
  artist_slug: string
  price: string
  created_at: string
}

/** Fila de `GET /admin/transactions/`: una transacción con datos de su orden. */
export interface AdminTransaction {
  id: string
  order_id: string
  buyer_email: string
  amount: string
  currency: string
  status: TransactionStatus
  total_amount: string
  order_type: 'COMPRA_DIRECTA' | 'SUBASTA'
  order_status: string
  wompi_transaction_id: string
  /** Por qué se devuelve un cobro que no pagó el pedido; vacío en los demás */
  refund_reason: RefundReason | ''
  refund_reference: string
  refunded_at: string | null
  /** Correo de quien registró el reembolso; vacío si lo avisó Wompi o no hay reembolso */
  refunded_by: string
  created_at: string
}

/** `POR_DEVOLVER` junta los cobros que hay que devolver: monto distinto y sin pedido por pagar. */
export type AdminTransactionFilter = TransactionStatus | 'POR_DEVOLVER' | ''

// ── Metrics ───────────────────────────────────────────────────────────────────

export async function getAdminMetrics() {
  const { data } = await axiosInstance.get<AdminMetrics>('/api/v1/admin/metrics/')
  return data
}

// ── Users ─────────────────────────────────────────────────────────────────────

/** Filtros del listado: el backend acepta `role` (valor del backend), `is_active` y `search`. */
export interface AdminUserFilters {
  role?: UserRole
  is_active?: boolean
  /** Palabras a buscar en el correo, el nombre o el apellido (en el servidor). */
  search?: string
  /** Solo las cuentas con las pujas bloqueadas por subastas ganadas sin pagar (#508). */
  bids_blocked?: boolean
  /** Página del listado (20 por página en el backend, #152). */
  page?: number
}

/** Una página de usuarios, con el total que cumple los filtros y el número de la página que se devolvió. */
export interface AdminUsersPage extends PaginatedResponse<AdminUserListItem> {
  page: number
}

export async function listAdminUsers(filters: AdminUserFilters = {}): Promise<AdminUsersPage> {
  const page = filters.page ?? 1
  const params: Record<string, string> = {}
  if (filters.role) params.role = mapRoleToBackendRole(filters.role)
  if (filters.is_active !== undefined) params.is_active = String(filters.is_active)
  if (filters.search?.trim()) params.search = filters.search.trim()
  if (filters.bids_blocked) params.bids_blocked = 'true'
  if (page > 1) params.page = String(page)
  try {
    const { data } = await axiosInstance.get<PaginatedResponse<AdminUserListItem>>('/api/v1/admin/users/', { params })
    // El backend envía roles en mayúsculas (ARTISTA, ADMINISTRADOR...): se normalizan
    return { ...data, page, results: data.results.map((user) => normalizeUser(user) as AdminUserListItem) }
  } catch (error) {
    // Borrar o suspender al último usuario de una página la deja vacía, y el backend responde 404: se muestra la
    // página anterior
    if (page > 1 && axios.isAxiosError(error) && error.response?.status === 404) {
      return listAdminUsers({ ...filters, page: page - 1 })
    }
    throw error
  }
}

export async function getAdminUser(uuid: string) {
  const { data } = await axiosInstance.get<User>(`/api/v1/admin/users/${uuid}/`)
  return data
}

export interface CreateAdminUserPayload {
  email: string
  first_name: string
  last_name: string
  role: UserRole
  phone?: string
}

/** RF34: crea una cuenta con cualquier rol. El backend le envía a la persona una contraseña temporal por correo. */
export async function createAdminUser(payload: CreateAdminUserPayload): Promise<AdminUserListItem> {
  const body = { ...payload, role: mapRoleToBackendRole(payload.role), phone: payload.phone ?? '' }
  const { data } = await axiosInstance.post<AdminUserListItem>('/api/v1/admin/users/', body)
  return normalizeUser(data) as AdminUserListItem
}

/**
 * Cambia el rol y/o suspende (`is_active: false`) o restaura (`true`) a un usuario. Suspender pide la razón, que el
 * backend le manda por correo a la persona (V-0037, G).
 */
export async function updateAdminUser(
  uuid: string,
  payload: { role?: UserRole; is_active?: boolean; suspension_reason?: string },
): Promise<AdminUserListItem> {
  const body: Record<string, unknown> = {}
  if (payload.role) body.role = mapRoleToBackendRole(payload.role)
  if (payload.is_active !== undefined) body.is_active = payload.is_active
  if (payload.suspension_reason !== undefined) body.suspension_reason = payload.suspension_reason
  const { data } = await axiosInstance.patch<AdminUserListItem>(`/api/v1/admin/users/${uuid}/`, body)
  return normalizeUser(data) as AdminUserListItem
}

/** «Habilitar pujas» (#508): reinicia el conteo de subastas ganadas sin pagar de la cuenta. */
export async function enableUserBids(uuid: string): Promise<AdminUserListItem> {
  const { data } = await axiosInstance.post<AdminUserListItem>(`/api/v1/admin/users/${uuid}/enable-bids/`)
  return normalizeUser(data) as AdminUserListItem
}

export async function deleteAdminUser(uuid: string): Promise<void> {
  await axiosInstance.delete(`/api/v1/admin/users/${uuid}/`)
}

// ── Artworks ──────────────────────────────────────────────────────────────────

/** RF43: marca o quita el respaldo de Corpocarnaval de un perfil de artista. */
export async function setArtistEndorsement(
  slug: string,
  endorsed: boolean,
): Promise<{ slug: string; is_endorsed: boolean; endorsed_at: string | null }> {
  const { data } = await axiosInstance.put(`/api/v1/admin/artists/${slug}/endorsement/`, { endorsed })
  return data
}

export async function getPendingArtworks(): Promise<PendingArtwork[]> {
  const { data } = await axiosInstance.get<PendingArtwork[]>('/api/v1/admin/artworks/pending/')
  return data
}

/** Responde `{ detail }`, no la obra. */
export async function moderateArtwork(
  uuid: string,
  payload: { status: string; reason?: string },
): Promise<{ detail: string }> {
  const { data } = await axiosInstance.post<{ detail: string }>(
    `/api/v1/admin/artworks/${uuid}/moderate/`,
    payload,
  )
  return data
}

/** Marca o desmarca una obra de prueba del piloto (V-0036). 409 si una orden por pagar la reserva o su subasta tiene pujas. */
export async function markPilotTestArtwork(uuid: string, isPilotTest: boolean): Promise<{ id: string; is_pilot_test: boolean }> {
  const { data } = await axiosInstance.patch<{ id: string; is_pilot_test: boolean }>(
    `/api/v1/admin/artworks/${uuid}/pilot-test/`,
    { is_pilot_test: isPilotTest },
  )
  return data
}

export async function deleteAdminArtwork(uuid: string): Promise<void> {
  await axiosInstance.delete(`/api/v1/artworks/${uuid}/delete/`)
}

export async function getAllArtworks(params?: { status?: string; page?: number }): Promise<Artwork[]> {
  const { data } = await axiosInstance.get<Artwork[] | { results?: Artwork[] }>(
    '/api/v1/artworks/',
    { params },
  )
  return listFrom(data)
}

// ── Events ────────────────────────────────────────────────────────────────────

export async function getPendingEvents(): Promise<Event[]> {
  const { data } = await axiosInstance.get<Event[] | { results: Event[] }>('/api/v1/events/', {
    params: { is_published: false },
  })
  return listFrom(data)
}

export async function getApprovedEvents(): Promise<Event[]> {
  const { data } = await axiosInstance.get<Event[] | { results: Event[] }>('/api/v1/events/', {
    params: { is_published: true },
  })
  return listFrom(data)
}

// Acciones dedicadas: además de publicar, notifican; y `reject` se niega a borrar
// eventos ya publicados (el DELETE genérico que se usaba antes sí los borraba).
export async function approveEvent(id: string): Promise<{ detail: string }> {
  const { data } = await axiosInstance.post<{ detail: string }>(`/api/v1/events/${id}/approve/`)
  return data
}

export async function rejectEvent(id: string): Promise<{ detail: string }> {
  const { data } = await axiosInstance.post<{ detail: string }>(`/api/v1/events/${id}/reject/`)
  return data
}

// ── Subastas ──────────────────────────────────────────────────────────────────
// El listado de pendientes sale de `getAuctions({ status: 'PENDIENTE' })` (auctions.api): el admin ve todas.

export async function approveAuction(id: string): Promise<{ detail: string }> {
  const { data } = await axiosInstance.post<{ detail: string }>(`/api/v1/auctions/${id}/approve/`)
  return data
}

export async function rejectAuction(id: string): Promise<{ detail: string }> {
  const { data } = await axiosInstance.post<{ detail: string }>(`/api/v1/auctions/${id}/reject/`)
  return data
}

// ── Transactions ──────────────────────────────────────────────────────────────

export async function getAdminTransactions(status: AdminTransactionFilter = ''): Promise<AdminTransaction[]> {
  const url = '/api/v1/admin/transactions/'
  const { data } = status
    ? await axiosInstance.get<AdminTransaction[]>(url, { params: { status } })
    : await axiosInstance.get<AdminTransaction[]>(url)
  return data
}

/** La administración ya devolvió un cobro que no pagó el pedido y lo registra con la referencia del reembolso. */
export async function registerTransactionRefund(id: string, reference: string): Promise<AdminTransaction> {
  const { data } = await axiosInstance.post<AdminTransaction>(`/api/v1/admin/transactions/${id}/refund/`, { reference })
  return data
}

/** Una entrada del registro de auditoría (`GET /admin/audit-log/`, HU-07, HU-31, HU-42): qué hizo la administración. */
export interface AuditLogEntry {
  id: string
  created_at: string
  actor_email: string
  action: AuditAction
  action_label: string
  /** cuenta, obra, subasta, evento, reclamo, cobro o pago a artista */
  target_type: string
  target_id: string
  /** El correo, el título o la orden: se lee aunque después se haya borrado */
  target_label: string
  /** Solo lo que cambió: `{ campo: [antes, después] }` */
  changes: Record<string, [unknown, unknown]>
  detail: string
}

/** Una página del registro de auditoría, lo más reciente primero; `action` filtra por una acción. */
export async function getAuditLog({ action = '', page = 1 }: { action?: AuditAction | ''; page?: number } = {}) {
  const params: Record<string, string> = {}
  if (action) params.action = action
  if (page > 1) params.page = String(page)
  const { data } = await axiosInstance.get<PaginatedResponse<AuditLogEntry>>('/api/v1/admin/audit-log/', { params })
  return data
}

/** Fila de `GET /admin/notifications/log/`: un evento del sistema y si su correo salió. */
export interface AdminNotificationLogEntry {
  id: string
  notification_type: string               // p. ej. ARTWORK_SOLD, PAYMENT_WEBHOOK, AUCTION_BID
  status: string                          // PENDIENTE | ENVIADO | FALLIDO | SIN_CORREO (NotificationLog.Status)
  user_email: string | null               // null: sin destinatario o la cuenta se eliminó
  sent_at: string
}

/** Registro completo (el backend no lo pagina), del más reciente al más antiguo. */
export async function getAdminNotificationsLog(): Promise<AdminNotificationLogEntry[]> {
  const { data } = await axiosInstance.get<AdminNotificationLogEntry[]>('/api/v1/admin/notifications/log/')
  return data
}
