import { CuentaDelReembolso } from '@/components/reclamos/cuenta-del-reembolso'
import { FotosDelReclamo } from '@/components/reclamos/fotos'
import { ESTADO_DEL_RECLAMO } from '@/components/reclamos/estado'
import type { Claim, Shipment } from '@/types'
import { formatCurrency } from '@/utils'

function queSigue(claim: Claim, artista: string): string {
  const monto = formatCurrency(claim.amount)
  switch (claim.status) {
    case 'ABIERTO':
      if (claim.reason === 'CANCELAR') {
        return `Le pedimos a ${artista} que acepte cancelar tu pedido. Si no responde, la administración decide.`
      }
      if (claim.reason === 'RETRACTO') {
        return claim.return_address
          ? `Devuelve la obra a ${claim.return_address}. El envío de la devolución lo pagas tú. Te devolvemos ${monto} cuando ${artista} confirme que la recibió.`
          : `${artista} nos va a dar la dirección para devolver la obra: te la enviamos apenas la tengamos.`
      }
      return 'La administración lo revisa y te avisa la decisión.'
    case 'POR_REEMBOLSAR':
      if (claim.needs_refund_account) {
        return claim.refund_account
          ? `Te devolvemos ${monto} por transferencia a ${claim.refund_account}.`
          : `Te devolvemos ${monto} por transferencia: escribe la cuenta donde quieres recibirlo.`
      }
      return `Te devolvemos ${monto} y te enviamos la referencia.`
    case 'REEMBOLSADO':
      return `Te devolvimos ${monto} ${claim.refund_method === 'WOMPI' ? 'por Wompi, al mismo medio con que pagaste' : 'por transferencia'} · referencia ${claim.refund_reference}.`
    default:
      return `La administración lo resolvió a favor de ${artista}.`
  }
}

/** El reclamo del comprador en su pedido: qué reportó, en qué va, la razón de la decisión y, si se la piden, la cuenta. */
export function ReclamoDelComprador({ envio }: { envio: Shipment }) {
  const claim = envio.claim
  if (!claim) return null
  const estado = ESTADO_DEL_RECLAMO[claim.status]
  return (
    <section aria-label="Tu reclamo" className="space-y-2 rounded-input bg-bg-subtle p-3">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <p className="font-medium text-text-primary">Reportaste: {claim.reason_display}</p>
        <span className={`rounded-tag px-2.5 py-0.5 text-[11px] font-medium ${estado.color}`}>{claim.status_display}</span>
      </div>
      {claim.description && <p className="whitespace-pre-line text-text-secondary">{claim.description}</p>}
      <FotosDelReclamo fotos={claim.photos} nombre="Tus fotos" />
      <p className="text-text-primary">{queSigue(claim, envio.artist_name)}</p>
      {claim.decision_note && <p className="text-text-secondary">Razón: {claim.decision_note}</p>}
      {claim.needs_refund_account && !claim.refund_account && <CuentaDelReembolso claim={claim} />}
    </section>
  )
}
