import { useEffect, useRef, useState } from 'react'
import { useQuery } from '@tanstack/react-query'
import { Link, useNavigate, useParams } from 'react-router-dom'
import { Clock } from 'lucide-react'

import { getOrder } from '@/api/marketplace.api'
import { Button } from '@/components/ui/button'
import { ROUTES } from '@/constants/routes'
import type { OrderStatus } from '@/types'

/** Cada cuánto se consulta la orden, y cuántas veces como máximo (10 minutos), como la app. */
export const INTERVALO_MS = 5000
export const MAX_CONSULTAS = 120

const RECHAZADA: OrderStatus[] = ['CANCELADO', 'REEMBOLSADO']

/**
 * Vuelta de Wompi. Con la orden en la ruta (`/payment/return/<orden>` desde la web, `/payment/pending/<orden>` si el pago
 * se inició en la app y el celular no la tiene) espera la confirmación del webhook y lleva al resultado, como la app. Sin
 * orden solo dice que el pago se está verificando.
 */
export default function PaymentPendingPage() {
  const { orderId } = useParams<{ orderId: string }>()
  const navigate = useNavigate()
  const consultas = useRef(0)
  const [agotado, setAgotado] = useState(false)

  const { data: orden } = useQuery({
    queryKey: ['order', orderId, 'pago'],
    queryFn: async () => {
      consultas.current += 1
      if (consultas.current >= MAX_CONSULTAS) setAgotado(true)
      return getOrder(orderId!)
    },
    enabled: Boolean(orderId),
    refetchInterval: (query) => {
      const estado = query.state.data?.status
      return agotado || query.state.data === null || (estado && estado !== 'PENDIENTE') ? false : INTERVALO_MS
    },
  })

  const estado = orden?.status
  useEffect(() => {
    if (estado === 'PAGADO') navigate(ROUTES.PAYMENT_SUCCESS, { replace: true, state: { orderId } })
    else if (estado && RECHAZADA.includes(estado)) navigate(ROUTES.PAYMENT_DECLINED, { replace: true, state: { orderId } })
  }, [estado, navigate, orderId])

  const esperando = Boolean(orderId) && orden !== null && !agotado

  return (
    <div className="min-h-screen pt-16 flex items-center justify-center px-6">
      <div className="max-w-md w-full text-center space-y-6">
        <Clock size={64} className="text-oro mx-auto" />
        <h1 className="font-display font-bold text-text-primary text-[32px]">
          Pago en proceso
        </h1>
        {esperando ? (
          <p role="status" className="font-body text-text-muted">
            Esperando la confirmación del pago… Esta página se actualiza sola.
          </p>
        ) : agotado ? (
          <p role="status" className="font-body text-text-muted">
            Aún no recibimos la confirmación. Puedes verificar más tarde en tus pedidos.
          </p>
        ) : (
          <p className="font-body text-text-muted">
            Tu transacción está siendo verificada. Esto puede tomar unos minutos.
            Te notificaremos cuando se confirme.
          </p>
        )}
        <div className="flex flex-col gap-3">
          <Link to={ROUTES.ORDERS}>
            <Button variant="primary" className="w-full">Revisar mis pedidos</Button>
          </Link>
          <Link to={ROUTES.HOME}>
            <Button variant="secondary" className="w-full">Volver al inicio</Button>
          </Link>
        </div>
      </div>
    </div>
  )
}
