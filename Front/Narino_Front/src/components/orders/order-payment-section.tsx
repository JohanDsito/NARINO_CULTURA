import { CreditCard, FileText } from 'lucide-react'
import { format } from 'date-fns'
import { es } from 'date-fns/locale'

import { Button } from '@/components/ui/button'
import { PAYMENT_METHOD_LABELS } from '@/constants/labels'
import type { useStartPayment } from '@/hooks/useStartPayment'
import type { Order } from '@/types'
import { isHttpUrl } from '@/utils/safeUrl'

interface OrderPaymentSectionProps {
  order: Order
  /** Hora de referencia para el plazo, tomada al abrir la página (el render debe ser puro) */
  now: number
  /** Una sola mutación para toda la página: mientras se abre un pago, ningún otro botón se puede tocar */
  startPayment: ReturnType<typeof useStartPayment>
}

/** Plazo para pagar, medio de pago, comprobante y "Pagar ahora" de una orden. */
export function OrderPaymentSection({ order, now, startPayment }: OrderPaymentSectionProps) {
  const dueAt = order.payment_due_at ? new Date(order.payment_due_at) : null
  const isPending = order.status === 'PENDIENTE'
  // La tarea del servidor cancela la orden unos minutos después; mientras tanto no se puede pagar
  const dueExpired = isPending && dueAt !== null && dueAt.getTime() <= now
  const method = order.payment?.payment_method
  // El comprobante es un enlace externo: solo se ofrece si es http(s)
  const rawReceipt = order.status === 'PAGADO' ? order.payment?.receipt_url : ''
  const receiptUrl = rawReceipt && isHttpUrl(rawReceipt) ? rawReceipt : ''

  return (
    <>
      {isPending && dueAt && (
        <p className="mt-3 font-body text-[12px] text-text-muted">
          {dueExpired
            ? 'El plazo para pagar venció: las obras volvieron al catálogo.'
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
        <div className="mt-4 flex justify-end">
          <Button
            size="sm"
            className="gap-1.5"
            disabled={startPayment.isPending}
            onClick={() => startPayment.mutate(order.id)}
          >
            <CreditCard size={14} />
            {startPayment.isPending && startPayment.variables === order.id ? 'Abriendo pago…' : 'Pagar ahora'}
          </Button>
        </div>
      )}
    </>
  )
}
