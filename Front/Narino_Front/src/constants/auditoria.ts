import { ARTWORK_STATUS, ROLE_LABELS, TRANSACTION_STATUS_LABELS } from '@/constants/labels'
import { normalizeUserRole } from '@/types/auth'

/** Las acciones del registro de auditoría (`AuditLog.Action` del backend), con la etiqueta del filtro. */
export const AUDIT_ACTIONS = {
  USUARIO_CREADO: 'Creó una cuenta',
  USUARIO_EDITADO: 'Editó una cuenta',
  USUARIO_ELIMINADO: 'Eliminó una cuenta',
  PUJAS_HABILITADAS: 'Habilitó las pujas',
  OBRA_APROBADA: 'Aprobó una obra',
  OBRA_RECHAZADA: 'Rechazó una obra',
  OBRA_RETIRADA: 'Retiró una obra del catálogo',
  OBRA_ELIMINADA: 'Eliminó una obra',
  SUBASTA_APROBADA: 'Aprobó una subasta',
  SUBASTA_RECHAZADA: 'Rechazó una subasta',
  EVENTO_APROBADO: 'Aprobó un evento',
  EVENTO_RECHAZADO: 'Rechazó un evento',
  RECLAMO_RESUELTO: 'Resolvió un reclamo',
  RECLAMO_CUENTA_PEDIDA: 'Pidió la cuenta para un reembolso',
  RECLAMO_REEMBOLSADO: 'Registró el reembolso de un reclamo',
  COBRO_REEMBOLSADO: 'Registró la devolución de un cobro',
  PAGO_A_ARTISTA: 'Registró un pago a un artista',
} as const

export type AuditAction = keyof typeof AUDIT_ACTIONS

/** Cómo se llama en el panel cada campo que puede cambiar. */
const CAMPOS: Record<string, string> = {
  role: 'Rol',
  is_active: 'Cuenta activa',
  is_verified: 'Correo verificado',
  first_name: 'Nombre',
  last_name: 'Apellido',
  phone: 'Teléfono',
  status: 'Estado',
}

/** Un valor del registro como lo lee la administración: roles y estados con su etiqueta, sí/no y «—» si no había. */
export function valorDeAuditoria(campo: string, valor: unknown): string {
  if (valor === null || valor === undefined || valor === '') return '—'
  if (typeof valor === 'boolean') return valor ? 'Sí' : 'No'
  const texto = String(valor)
  if (campo === 'role') return ROLE_LABELS[normalizeUserRole(texto)]
  if (campo === 'status') return ARTWORK_STATUS[texto]?.label ?? TRANSACTION_STATUS_LABELS[texto]?.label ?? texto
  return texto
}

/** Cada cambio en una línea: «Rol: Comprador → Artista». */
export function cambiosDeAuditoria(cambios: Record<string, [unknown, unknown]>): string[] {
  return Object.entries(cambios).map(
    ([campo, [antes, despues]]) =>
      `${CAMPOS[campo] ?? campo}: ${valorDeAuditoria(campo, antes)} → ${valorDeAuditoria(campo, despues)}`,
  )
}
