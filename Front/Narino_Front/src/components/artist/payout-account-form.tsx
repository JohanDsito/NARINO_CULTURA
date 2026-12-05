import { useEffect } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { useForm, useWatch } from 'react-hook-form'
import { zodResolver } from '@hookform/resolvers/zod'
import { Landmark } from 'lucide-react'
import { toast } from 'sonner'

import { getMyPayoutAccount, saveMyPayoutAccount, type PayoutAccount } from '@/api/payouts.api'
import { CamposDeCuenta } from '@/components/forms/campos-de-cuenta'
import { CUENTA_VACIA, esquemaDeCuenta, type ValoresDeCuenta } from '@/components/forms/esquema-de-cuenta'
import { Button } from '@/components/ui/button'
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card'
import { Skeleton } from '@/components/ui/skeleton'
import { getApiErrorMessage } from '@/utils/apiError'

const PAYOUT_ACCOUNT_QUERY_KEY = ['payout-account', 'me'] as const

/**
 * «Datos de pago» del artista (#480): a quién y adónde le transfiere la plataforma lo que le corresponde de sus
 * ventas. Solo él los ve completos (y un administrador, para pagarle).
 */
export function PayoutAccountForm() {
  const queryClient = useQueryClient()
  const cuenta = useQuery({ queryKey: PAYOUT_ACCOUNT_QUERY_KEY, queryFn: getMyPayoutAccount })
  const form = useForm<ValoresDeCuenta>({ resolver: zodResolver(esquemaDeCuenta), defaultValues: CUENTA_VACIA })
  const { register, handleSubmit, reset, control, formState } = form
  const errors = formState.errors

  useEffect(() => {
    if (cuenta.data) reset({ ...CUENTA_VACIA, ...cuenta.data })
  }, [cuenta.data, reset])

  const guardar = useMutation({
    mutationFn: (valores: ValoresDeCuenta) => saveMyPayoutAccount(valores as PayoutAccount),
    onSuccess: async (guardada) => {
      queryClient.setQueryData(PAYOUT_ACCOUNT_QUERY_KEY, guardada)
      await queryClient.invalidateQueries({ queryKey: ['my-payouts'] })
      toast.success('Guardamos tus datos de pago.')
    },
    onError: (error) => toast.error(getApiErrorMessage(error)),
  })

  const nequi = useWatch({ control, name: 'method' }) === 'NEQUI'

  return (
    <Card>
      <CardHeader className="pb-3">
        <CardTitle nivel={2} className="flex items-center gap-2 text-lg">
          <Landmark size={18} aria-hidden />
          Datos de pago
        </CardTitle>
        <p className="text-sm text-text-secondary">
          Aquí te transferimos lo que te corresponde de tus ventas. Solo tú y el equipo que hace los pagos ven estos datos.
        </p>
      </CardHeader>
      <CardContent>
        {cuenta.isLoading ? (
          <Skeleton className="h-64 w-full" />
        ) : (
          <form
            className="grid gap-4 sm:grid-cols-2"
            aria-label="Datos de pago"
            onSubmit={handleSubmit((valores) => guardar.mutate(valores))}
            noValidate
          >
            <CamposDeCuenta register={register} errors={errors} nequi={nequi} medio="¿Dónde recibes el pago?" />
            <div className="sm:col-span-2">
              <Button type="submit" disabled={guardar.isPending}>
                {guardar.isPending ? 'Guardando…' : 'Guardar datos de pago'}
              </Button>
            </div>
          </form>
        )}
      </CardContent>
    </Card>
  )
}
