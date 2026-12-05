import { Link } from 'react-router-dom'
import { CreditCard, FileText, Truck } from 'lucide-react'
import { format } from 'date-fns'
import { es } from 'date-fns/locale'

import { DeclineOfferButton } from '@/components/orders/decline-offer-button'
import { Badge } from '@/components/ui/badge'
import { Button } from '@/components/ui/button'
import { PAYMENT_METHOD_LABELS } from '@/constants/labels'
import { ROUTES } from '@/constants/routes'
import { TEXTOS_ENTREGA } from '@/constants/textos-entrega'
import { TEXTOS_SUBASTA } from '@/constants/textos-subasta'
import type { useStartPayment } from '@/hooks/useStartPayment'
import type { Order } from '@/types'
import { isHttpUrl } from '@/utils/safeUrl'

interface OrderPaymentSectionProps {
  order: Order
  /** Hora de referencia para el plazo, tomada al abrir la página (el render debe ser puro) */
  now: number
  /** Una sola mutación para toda la página: mientras se abre un pago, ningún otro botón se puede tocar */
  startPayment: ReturnType<typeof useStartPayment>
  /** En el detalle la entrega se elige ahí mismo; en la lista, «Elige cómo recibir tu obra» lleva al detalle */
  enDetalle?: boolean
}

/** Plazo para pagar, medio de pago, comprobante y "Pagar ahora" de una orden. */
export function OrderPaymentSection({ order, now, startPayment, enDetalle = false }: OrderPaymentSectionProps) {
  const dueAt = order.payment_due_at ? new Date(order.payment_due_at) : null
  const isPending = order.status === 'PENDIENTE'
  // Subasta (#508): si no se paga, la obra puede ofrecerse al segundo postor, no siempre vuelve al catálogo
  const isAuction = order.order_type === 'SUBASTA'
  const offer = isPending && Boolean(order.is_second_offer)
  // La tarea del servidor cancela la orden unos minutos después; mientras tanto no se puede pagar
  const dueExpired = isPending && dueAt !== null && dueAt.getTime() <= now
  // V-0037: sin la entrega elegida no se sabe cuánto cobrar; el backend no abre el pago
  const sinEntrega = order.shipments.length === 0
  const method = order.payment?.payment_method
  // El comprobante es un enlace externo: solo se ofrece si es http(s)
  const rawReceipt = order.status === 'PAGADO' ? order.payment?.receipt_url : ''
  const receiptUrl = rawReceipt && isHttpUrl(rawReceipt) ? rawReceipt : ''

  return (
    <>
      {offer && (
        <p className="mt-3">
          <Badge variant="oro">{TEXTOS_SUBASTA.ofertaPorTuPuja}</Badge>
        </p>
      )}

      {isPending && dueAt && (
        <p className="mt-3 font-body text-[12px] text-text-muted">
          {dueExpired
            ? isAuction
              ? 'El plazo para pagar venció.'
              : 'El plazo para pagar venció: las obras volvieron al catálogo.'
            : isAuction
              ? `Paga antes del ${format(dueAt, "d 'de' MMMM, h:mm a", { locale: es })}.`
              : `Paga antes del ${format(dueAt, "d 'de' MMMM, h:mm a", { locale: es })} o las obras volverán al catálogo.`}
        </p>
      )}

      {(method || receiptUrl) && (
        <div className="mt-3 flex flex-wrap items-center justify-between gap-2">
          {method && order.status === 'PAGADO' && (
            <p className="font-body text-[12px] text-text-muted">
              Pagado con {PAYMENT_METHOD_LABELS[method] ?? method}
            </p>
          )}
          {receiptUrl && (
            <a
              href={receiptUrl}
              target="_blank"
              rel="noopener noreferrer"
              className="inline-flex items-center gap-1.5 font-body text-[13px] font-semibold text-azul hover:underline"
            >
              <FileText size={14} />
              Ver comprobante
            </a>
          )}
        </div>
      )}

      {isPending && !dueExpired && (
        <div className="mt-4 flex flex-wrap justify-end gap-2">
          {offer && <DeclineOfferButton orderId={order.id} disabled={startPayment.isPending} />}
          {sinEntrega ? (
            enDetalle ? (
              <p className="font-body text-[12px] text-text-muted">Elige cómo recibir tu obra antes de pagar.</p>
            ) : (
              <Button asChild size="sm" className="gap-1.5">
                <Link to={ROUTES.ORDER_DETAIL(order.id)}>
                  <Truck size={14} />
                  {TEXTOS_ENTREGA.eligeComoRecibir}
                </Link>
              </Button>
            )
          ) : (
            <Button
              size="sm"
              className="gap-1.5"
              disabled={startPayment.isPending}
              onClick={() => startPayment.mutate(order.id)}
            >
              <CreditCard size={14} />
              {startPayment.isPending && startPayment.variables === order.id ? 'Abriendo pago…' : 'Pagar ahora'}
            </Button>
          )}
        </div>
      )}
    </>
  )
}
