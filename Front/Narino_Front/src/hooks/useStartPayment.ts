import { useMutation } from '@tanstack/react-query'
import { useNavigate } from 'react-router-dom'
import { toast } from 'sonner'

import { buildWompiCheckoutUrl, initiatePayment } from '@/api/payments.api'
import { ROUTES } from '@/constants/routes'
import { usePilotStore } from '@/store/pilotStore'
import { getApiErrorMessage } from '@/utils/apiError'

/**
 * Inicia el pago de una orden PENDIENTE y abre el Web Checkout de Wompi. Wompi vuelve a `/payment/return/<orden>`, que
 * espera la confirmación del webhook.
 *
 * En la prueba piloto (V-0036) Wompi se abre en otra pestaña, para que la franja con los datos de la tarea siga a la
 * vista, y esta pestaña pasa a esperar la confirmación. Si el navegador bloquea la pestaña, se abre en esta.
 */
export function useStartPayment() {
  const navigate = useNavigate()

  return useMutation({
    mutationFn: (orderId: string) => initiatePayment(orderId),
    onSuccess: (payment, orderId) => {
      const vuelta = ROUTES.PAYMENT_RETURN(orderId)
      const url = buildWompiCheckoutUrl(payment, `${window.location.origin}${vuelta}`)
      if (!url) {
        toast.error('La pasarela de pago no está configurada. Intenta más tarde.')
        navigate(ROUTES.ORDERS, { state: { orderId } })
        return
      }
      if (usePilotStore.getState().codigo) {
        const pestana = window.open(url, '_blank')
        if (pestana) {
          // Lo mismo que `noopener`, que no se pasa porque con él `window.open` devuelve null y no se sabría si se abrió
          pestana.opener = null
          navigate(vuelta)
          return
        }
      }
      window.location.assign(url)
    },
    onError: (error) => toast.error(getApiErrorMessage(error)),
  })
}
