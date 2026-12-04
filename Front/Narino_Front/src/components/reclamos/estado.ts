import type { ClaimStatus } from '@/types'

/** El color de cada estado de un reclamo; la etiqueta la da el backend (`status_display`). */
export const ESTADO_DEL_RECLAMO: Record<ClaimStatus, { plural: string; color: string }> = {
  ABIERTO: { plural: 'Abiertos', color: 'bg-error/10 text-error' },
  POR_REEMBOLSAR: { plural: 'Por reembolsar', color: 'bg-oro-pale text-oro' },
  REEMBOLSADO: { plural: 'Reembolsados', color: 'bg-indigo-pale text-indigo' },
  RECHAZADO: { plural: 'A favor del artista', color: 'bg-bg-subtle text-text-muted' },
}
