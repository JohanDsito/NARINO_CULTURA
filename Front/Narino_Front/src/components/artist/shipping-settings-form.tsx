import { useEffect } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { Controller, useForm, useWatch } from 'react-hook-form'
import { zodResolver } from '@hookform/resolvers/zod'
import { Truck } from 'lucide-react'
import { toast } from 'sonner'
import { z } from 'zod'

import { getMyShippingSettings, saveMyShippingSettings } from '@/api/shipping.api'
import { FormField } from '@/components/forms'
import { LugarSelect } from '@/components/shipping/lugar-select'
import { Button } from '@/components/ui/button'
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card'
import { Input } from '@/components/ui/input'
import { Skeleton } from '@/components/ui/skeleton'
import { LARGO, MONTO } from '@/constants/limites'
import { TEXTOS_ENTREGA } from '@/constants/textos-entrega'
import { TEXTOS_RECLAMO } from '@/constants/textos-reclamo'
import type { ShippingSettings } from '@/types'
import { getApiErrorMessage } from '@/utils/apiError'
import { SHIPPING_SETTINGS_QUERY_KEY } from '@/utils/entrega'

const TARIFA_INVALIDA = 'Escribe la tarifa en pesos, sin puntos ni comas.'
const tarifa = z
  .string()
  .trim()
  .refine((v) => v === '' || (/^\d+$/.test(v) && Number(v) <= MONTO.maximo), TARIFA_INVALIDA)

// Las reglas de ShippingSettingsSerializer, con sus mismos mensajes
const schema = z
  .object({
    origin_municipality: z.string().min(1, 'Elige un municipio de la lista.'),
    ships: z.boolean(),
    rate_local: tarifa,
    rate_department: tarifa,
    rate_national: tarifa,
    pickup: z.boolean(),
    pickup_address: z.string().trim().max(LARGO.puntoDeEntrega),
    pickup_schedule: z.string().trim().max(LARGO.horarioDeEntrega),
    return_address: z.string().trim().max(LARGO.direccionDeDevolucion),
    dispatch_days: z.coerce
      .number<string>()
      .int('El plazo de despacho va de 1 a 10 días hábiles.')
      .min(1, 'El plazo de despacho va de 1 a 10 días hábiles.')
      .max(10, 'El plazo de despacho va de 1 a 10 días hábiles.'),
  })
  .superRefine((v, ctx) => {
    if (!v.ships && !v.pickup) {
      ctx.addIssue({
        code: 'custom',
        path: ['ships'],
        message: 'Elige al menos una forma de entrega: envío por transportadora o recoger en persona.',
      })
    }
    if (v.ships && !v.rate_local && !v.rate_department && !v.rate_national) {
      ctx.addIssue({ code: 'custom', path: ['rate_local'], message: 'Pon la tarifa de al menos una zona, o marca «gratis» (0).' })
    }
    if (v.pickup && !v.pickup_address) {
      ctx.addIssue({ code: 'custom', path: ['pickup_address'], message: 'Escribe la dirección o el punto donde entregas.' })
    }
  })

type Valores = z.input<typeof schema>
type Validos = z.output<typeof schema>

const VACIO: Valores = {
  origin_municipality: '',
  ships: true,
  rate_local: '',
  rate_department: '',
  rate_national: '',
  pickup: false,
  pickup_address: '',
  pickup_schedule: '',
  return_address: '',
  dispatch_days: '5',
}

/** "12000.00" → "12000"; null (no envía a esa zona) → "". */
const aTexto = (monto: string | null) => (monto === null ? '' : String(Math.round(Number(monto))))
const aMonto = (texto: string) => (texto === '' ? null : texto)

function desdeElBackend(s: ShippingSettings): Valores {
  return {
    origin_municipality: s.origin_municipality,
    ships: s.ships,
    rate_local: aTexto(s.rate_local),
    rate_department: aTexto(s.rate_department),
    rate_national: aTexto(s.rate_national),
    pickup: s.pickup,
    pickup_address: s.pickup_address,
    pickup_schedule: s.pickup_schedule,
    return_address: s.return_address,
    dispatch_days: String(s.dispatch_days),
  }
}

const ZONAS = [
  { campo: 'rate_local', label: 'A tu municipio' },
  { campo: 'rate_department', label: 'Al resto de tu departamento' },
  { campo: 'rate_national', label: 'Al resto de Colombia' },
] as const

/**
 * «Envíos» del artista (V-0037): cómo entrega sus obras y cuánto cobra. Sin esto no puede vender: el comprador
 * elige en el carrito entre las formas que el artista ofrece.
 */
export function ShippingSettingsForm() {
  const queryClient = useQueryClient()
  const envios = useQuery({ queryKey: SHIPPING_SETTINGS_QUERY_KEY, queryFn: getMyShippingSettings })
  const { register, handleSubmit, reset, control, formState } = useForm<Valores, unknown, Validos>({
    resolver: zodResolver(schema),
    defaultValues: VACIO,
  })
  const errors = formState.errors

  useEffect(() => {
    if (envios.data) reset(desdeElBackend(envios.data))
  }, [envios.data, reset])

  const guardar = useMutation({
    mutationFn: (v: Validos) =>
      saveMyShippingSettings({
        ...v,
        rate_local: aMonto(v.rate_local),
        rate_department: aMonto(v.rate_department),
        rate_national: aMonto(v.rate_national),
      }),
    onSuccess: (guardados) => {
      queryClient.setQueryData(SHIPPING_SETTINGS_QUERY_KEY, guardados)
      toast.success('Guardamos tus envíos.')
    },
    onError: (error) => toast.error(getApiErrorMessage(error)),
  })

  const ships = useWatch({ control, name: 'ships' })
  const pickup = useWatch({ control, name: 'pickup' })

  return (
    <Card>
      <CardHeader className="pb-3">
        <CardTitle nivel={2} className="flex items-center gap-2 text-lg">
          <Truck size={18} aria-hidden />
          {TEXTOS_ENTREGA.envios}
        </CardTitle>
        <p className="text-sm text-text-secondary">
          Cómo entregas tus obras y cuánto cobras. Lo que pague el comprador por el envío te llega completo, sin comisión.
        </p>
        {envios.isSuccess && envios.data === null && (
          <p className="text-sm font-medium text-oro">Configura tus envíos para poder vender tus obras.</p>
        )}
      </CardHeader>
      <CardContent>
        {envios.isLoading ? (
          <Skeleton className="h-64 w-full" />
        ) : (
          <form
            className="grid gap-4 sm:grid-cols-2"
            aria-label={TEXTOS_ENTREGA.envios}
            onSubmit={handleSubmit((v) => guardar.mutate(v))}
            noValidate
          >
            <Controller
              control={control}
              name="origin_municipality"
              render={({ field }) => (
                <LugarSelect
                  id="origen"
                  label="Municipio desde donde envías"
                  value={field.value}
                  onChange={field.onChange}
                  error={errors.origin_municipality?.message}
                />
              )}
            />

            <fieldset className="space-y-3 rounded-input border border-border p-3 sm:col-span-2">
              <legend className="px-1 text-sm font-medium text-text-primary">Formas de entrega</legend>
              <label className="flex items-center gap-2 text-sm text-text-primary">
                <input type="checkbox" className="h-4 w-4 rounded border-border text-azul focus:ring-azul" {...register('ships')} />
                {TEXTOS_ENTREGA.envioTransportadora}
              </label>
              {ships && (
                <div className="grid gap-3 sm:grid-cols-3">
                  {ZONAS.map(({ campo, label }) => (
                    <FormField key={campo} id={campo} label={label} error={errors[campo]?.message}>
                      <Input id={campo} inputMode="numeric" placeholder={TEXTOS_ENTREGA.noEnvioAEstaZona} {...register(campo)} />
                    </FormField>
                  ))}
                  <p className="text-xs text-text-secondary sm:col-span-3">
                    En pesos. Vacía: no envías a esa zona. 0: envío gratis.
                  </p>
                </div>
              )}
              <label className="flex items-center gap-2 text-sm text-text-primary">
                <input type="checkbox" className="h-4 w-4 rounded border-border text-azul focus:ring-azul" {...register('pickup')} />
                {TEXTOS_ENTREGA.recogerEnPersona}
              </label>
              {pickup && (
                <div className="grid gap-3 sm:grid-cols-2">
                  <FormField
                    id="pickup_address"
                    label="Dónde entregas"
                    error={errors.pickup_address?.message}
                    hint="El comprador lo ve solo después de pagar."
                  >
                    <Input id="pickup_address" maxLength={LARGO.puntoDeEntrega} {...register('pickup_address')} />
                  </FormField>
                  <FormField id="pickup_schedule" label="Horario (opcional)">
                    <Input id="pickup_schedule" maxLength={LARGO.horarioDeEntrega} placeholder="Lunes a viernes, 9 a. m. a 5 p. m." {...register('pickup_schedule')} />
                  </FormField>
                </div>
              )}
              {errors.ships?.message && <p className="text-xs text-error">{errors.ships.message}</p>}
            </fieldset>

            <FormField
              id="return_address"
              label={`${TEXTOS_RECLAMO.direccionDeDevolucion} (opcional)`}
              hint="Si un comprador devuelve una obra por el derecho de retracto, se la damos. Vacía, le damos el punto donde entregas."
              className="sm:col-span-2"
            >
              <Input id="return_address" maxLength={LARGO.direccionDeDevolucion} {...register('return_address')} />
            </FormField>

            <FormField
              id="dispatch_days"
              label={`${TEXTOS_ENTREGA.plazoDeDespacho} (días hábiles)`}
              error={errors.dispatch_days?.message}
              hint="Cuánto te demoras en despachar o tener lista la obra después del pago."
            >
              <Input id="dispatch_days" type="number" min={1} max={10} {...register('dispatch_days')} />
            </FormField>

            <div className="sm:col-span-2">
              <Button type="submit" disabled={guardar.isPending}>
                {guardar.isPending ? 'Guardando…' : 'Guardar envíos'}
              </Button>
            </div>
          </form>
        )}
      </CardContent>
    </Card>
  )
}
