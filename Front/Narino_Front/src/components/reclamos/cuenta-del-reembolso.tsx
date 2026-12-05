import { useMutation, useQueryClient } from '@tanstack/react-query'
import { useForm, useWatch } from 'react-hook-form'
import { zodResolver } from '@hookform/resolvers/zod'
import { toast } from 'sonner'

import { sendRefundAccount } from '@/api/claims.api'
import { CamposDeCuenta } from '@/components/forms/campos-de-cuenta'
import { CUENTA_VACIA, esquemaDeCuenta, type ValoresDeCuenta } from '@/components/forms/esquema-de-cuenta'
import { Button } from '@/components/ui/button'
import { TEXTOS_RECLAMO } from '@/constants/textos-reclamo'
import { useUnSoloEnvio } from '@/hooks/useUnSoloEnvio'
import type { Claim, RefundAccount } from '@/types'
import { getApiErrorMessage } from '@/utils/apiError'

/** La cuenta donde el comprador recibe el reembolso por transferencia: solo cuando se la piden. */
export function CuentaDelReembolso({ claim }: { claim: Claim }) {
  const queryClient = useQueryClient()
  const { register, handleSubmit, control, formState } = useForm<ValoresDeCuenta>({
    resolver: zodResolver(esquemaDeCuenta),
    defaultValues: CUENTA_VACIA,
  })
  const guardar = useMutation({
    mutationFn: (valores: ValoresDeCuenta) => sendRefundAccount(claim.id, valores as RefundAccount),
    onSuccess: async () => {
      await Promise.all([
        queryClient.invalidateQueries({ queryKey: ['order'] }),
        queryClient.invalidateQueries({ queryKey: ['orders'] }),
      ])
      toast.success('Guardamos tu cuenta. Te avisamos cuando hagamos la transferencia.')
    },
    onError: (error) => toast.error(getApiErrorMessage(error)),
  })
  const guardarUnaVez = useUnSoloEnvio(guardar.mutateAsync)
  const nequi = useWatch({ control, name: 'method' }) === 'NEQUI'

  return (
    <form
      className="grid gap-3 rounded-input border border-border p-3 sm:grid-cols-2"
      aria-label={TEXTOS_RECLAMO.cuentaDelReembolso}
      onSubmit={handleSubmit((valores) => void guardarUnaVez(valores))}
      noValidate
    >
      <p className="font-medium text-text-primary sm:col-span-2">{TEXTOS_RECLAMO.cuentaDelReembolso}</p>
      <p className="text-[13px] text-text-secondary sm:col-span-2">
        Solo la ve la administración, para hacerte la transferencia. Cuando te la hagamos, borramos los datos y guardamos
        solo los últimos 4 dígitos.
      </p>
      <CamposDeCuenta
        register={register}
        errors={formState.errors}
        nequi={nequi}
        medio="¿Dónde recibes el reembolso?"
        prefijo={`reembolso-${claim.id}-`}
      />
      <div className="sm:col-span-2">
        <Button type="submit" size="sm" disabled={guardar.isPending}>
          {guardar.isPending ? 'Guardando…' : 'Guardar la cuenta'}
        </Button>
      </div>
    </form>
  )
}
