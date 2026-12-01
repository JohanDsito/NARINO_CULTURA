import { useEffect } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { useForm, useWatch } from 'react-hook-form'
import { zodResolver } from '@hookform/resolvers/zod'
import { Landmark } from 'lucide-react'
import { toast } from 'sonner'
import { z } from 'zod'

import { getMyPayoutAccount, saveMyPayoutAccount, type PayoutAccount } from '@/api/payouts.api'
import { FormField } from '@/components/forms'
import { Button } from '@/components/ui/button'
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card'
import { Input } from '@/components/ui/input'
import { LARGO } from '@/constants/limites'
import { Select } from '@/components/ui/select'
import { Skeleton } from '@/components/ui/skeleton'
import { getApiErrorMessage } from '@/utils/apiError'

const PAYOUT_ACCOUNT_QUERY_KEY = ['payout-account', 'me'] as const

// Las mismas reglas del backend (PayoutAccountSerializer), con sus mismos mensajes
const schema = z
  .object({
    holder_name: z.string().trim().min(1, 'Escribe el nombre del titular.').max(120),
    document_type: z.enum(['CC', 'CE', 'NIT', 'PASAPORTE']),
    document_number: z
      .string()
      .trim()
      .regex(/^[0-9A-Za-z-]{5,20}$/, 'Escribe el número de documento sin espacios ni puntos (5 a 20 caracteres).'),
    method: z.enum(['BANCO', 'NEQUI']),
    bank_name: z.string().trim(),
    account_type: z.enum(['', 'AHORROS', 'CORRIENTE']),
    account_number: z.string().trim(),
    nequi_phone: z.string().trim(),
  })
  .superRefine((v, ctx) => {
    const falta = (path: keyof typeof v, message: string) => ctx.addIssue({ code: 'custom', path: [path], message })
    if (v.method === 'NEQUI') {
      if (!/^3\d{9}$/.test(v.nequi_phone)) falta('nequi_phone', 'Escribe el celular de Nequi: 10 dígitos, empieza por 3.')
      return
    }
    if (!v.bank_name) falta('bank_name', 'Escribe el banco.')
    if (!v.account_type) falta('account_type', 'Elige si la cuenta es de ahorros o corriente.')
    if (!/^\d{6,20}$/.test(v.account_number)) falta('account_number', 'Escribe el número de cuenta, solo dígitos (6 a 20).')
  })

type Valores = z.infer<typeof schema>

const VACIO: Valores = {
  holder_name: '',
  document_type: 'CC',
  document_number: '',
  method: 'BANCO',
  bank_name: '',
  account_type: '',
  account_number: '',
  nequi_phone: '',
}

/**
 * «Datos de pago» del artista (#480): a quién y adónde le transfiere la plataforma lo que le corresponde de sus
 * ventas. Solo él los ve completos (y un administrador, para pagarle).
 */
export function PayoutAccountForm() {
  const queryClient = useQueryClient()
  const cuenta = useQuery({ queryKey: PAYOUT_ACCOUNT_QUERY_KEY, queryFn: getMyPayoutAccount })
  const form = useForm<Valores>({ resolver: zodResolver(schema), defaultValues: VACIO })
  const { register, handleSubmit, reset, control, formState } = form
  const errors = formState.errors

  useEffect(() => {
    if (cuenta.data) reset({ ...VACIO, ...cuenta.data })
  }, [cuenta.data, reset])

  const guardar = useMutation({
    mutationFn: (valores: Valores) => saveMyPayoutAccount(valores as PayoutAccount),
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
            <FormField id="holder_name" label="Titular" error={errors.holder_name?.message} className="sm:col-span-2">
              <Input id="holder_name" autoComplete="name" maxLength={LARGO.titularPago} {...register('holder_name')} />
            </FormField>
            <FormField id="document_type" label="Tipo de documento">
              <Select id="document_type" {...register('document_type')}>
                <option value="CC">Cédula de ciudadanía</option>
                <option value="CE">Cédula de extranjería</option>
                <option value="NIT">NIT</option>
                <option value="PASAPORTE">Pasaporte</option>
              </Select>
            </FormField>
            <FormField id="document_number" label="Número de documento" error={errors.document_number?.message}>
              <Input id="document_number" autoComplete="off" maxLength={LARGO.documentoPago} {...register('document_number')} />
            </FormField>
            <FormField id="method" label="¿Dónde recibes el pago?" className="sm:col-span-2">
              <Select id="method" {...register('method')}>
                <option value="BANCO">Cuenta bancaria</option>
                <option value="NEQUI">Nequi</option>
              </Select>
            </FormField>
            {nequi ? (
              <FormField id="nequi_phone" label="Celular de Nequi" error={errors.nequi_phone?.message} className="sm:col-span-2">
                <Input id="nequi_phone" inputMode="numeric" autoComplete="off" maxLength={LARGO.celularNequi} {...register('nequi_phone')} />
              </FormField>
            ) : (
              <>
                <FormField id="bank_name" label="Banco" error={errors.bank_name?.message}>
                  <Input id="bank_name" autoComplete="off" maxLength={LARGO.bancoPago} {...register('bank_name')} />
                </FormField>
                <FormField id="account_type" label="Tipo de cuenta" error={errors.account_type?.message}>
                  <Select id="account_type" {...register('account_type')}>
                    <option value="">Elige uno</option>
                    <option value="AHORROS">Ahorros</option>
                    <option value="CORRIENTE">Corriente</option>
                  </Select>
                </FormField>
                <FormField id="account_number" label="Número de cuenta" error={errors.account_number?.message} className="sm:col-span-2">
                  <Input id="account_number" inputMode="numeric" autoComplete="off" maxLength={LARGO.cuentaPago} {...register('account_number')} />
                </FormField>
              </>
            )}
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
