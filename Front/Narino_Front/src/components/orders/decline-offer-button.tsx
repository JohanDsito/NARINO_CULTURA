import { useState } from 'react'
import { useMutation, useQueryClient } from '@tanstack/react-query'
import { toast } from 'sonner'

import { declineAuctionOffer } from '@/api/marketplace.api'
import { Button } from '@/components/ui/button'
import { ConfirmDialog } from '@/components/ui/confirm-dialog'
import { TEXTOS_SUBASTA } from '@/constants/textos-subasta'
import { getApiErrorMessage } from '@/utils/apiError'

interface DeclineOfferButtonProps {
  orderId: string
  /** Mientras se abre un pago no se puede rechazar la oferta (y al revés). */
  disabled: boolean
}

/** «No me interesa» (#508): el segundo postor rechaza la obra de subasta que se le ofreció, con confirmación. */
export function DeclineOfferButton({ orderId, disabled }: DeclineOfferButtonProps) {
  const queryClient = useQueryClient()
  const [asking, setAsking] = useState(false)
  const decline = useMutation({
    mutationFn: () => declineAuctionOffer(orderId),
    onSuccess: async () => {
      toast.success(TEXTOS_SUBASTA.ofertaRechazada)
      await Promise.all([
        queryClient.invalidateQueries({ queryKey: ['orders'] }),
        queryClient.invalidateQueries({ queryKey: ['order', orderId] }),
      ])
    },
    onError: (error) => toast.error(getApiErrorMessage(error)),
    onSettled: () => setAsking(false),
  })

  return (
    <>
      <Button variant="outline" size="sm" disabled={disabled || decline.isPending} onClick={() => setAsking(true)}>
        {TEXTOS_SUBASTA.noMeInteresa}
      </Button>
      <ConfirmDialog
        open={asking}
        title={TEXTOS_SUBASTA.rechazarOfertaTitulo}
        description={<p>{TEXTOS_SUBASTA.rechazarOfertaTexto}</p>}
        confirmLabel={TEXTOS_SUBASTA.noMeInteresa}
        tone="danger"
        isPending={decline.isPending}
        onConfirm={() => decline.mutate()}
        onCancel={() => setAsking(false)}
      />
    </>
  )
}
