import { Link } from 'react-router-dom'
import { XCircle } from 'lucide-react'
import { Button } from '@/components/ui/button'
import { ROUTES } from '@/constants/routes'

export default function PaymentDeclinedPage() {
  return (
    <div className="min-h-screen pt-16 flex items-center justify-center px-6">
      <div className="max-w-md w-full text-center space-y-6">
        <XCircle size={64} className="text-error mx-auto" />
        <h1 className="font-display font-bold text-text-primary text-[32px]">
          Pago rechazado
        </h1>
        <p className="font-body text-text-muted">
          Tu transacción no fue aprobada. Las obras que siguen disponibles volvieron a tu carrito: verifica los datos de
          tu método de pago e intenta de nuevo.
        </p>
        <p className="font-body text-text-muted">
          Si era el pago de una subasta, la obra sigue reservada para ti: en tus pedidos hay una orden nueva para pagarla
          antes del plazo.
        </p>
        <div className="flex flex-col gap-3">
          <Link to={ROUTES.CHECKOUT}>
            <Button variant="primary" className="w-full">Intentar de nuevo</Button>
          </Link>
          <Link to={ROUTES.ORDERS}>
            <Button variant="secondary" className="w-full">Ver mis pedidos</Button>
          </Link>
          <Link to={ROUTES.ARTWORKS}>
            <Button variant="secondary" className="w-full">Volver al catálogo</Button>
          </Link>
        </div>
      </div>
    </div>
  )
}
