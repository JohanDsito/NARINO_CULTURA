import { useMutation, useQueryClient } from '@tanstack/react-query'
import { Controller, useForm } from 'react-hook-form'
import { zodResolver } from '@hookform/resolvers/zod'
import { toast } from 'sonner'
import { z } from 'zod'

import { createAddress, updateAddress } from '@/api/shipping.api'
import { FormField } from '@/components/forms'
import { LugarSelect } from '@/components/shipping/lugar-select'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { LARGO } from '@/constants/limites'
import type { Address, AddressInput } from '@/types'
import { getApiErrorMessage } from '@/utils/apiError'
import { ADDRESSES_QUERY_KEY } from '@/utils/entrega'
import { PHONE_MESSAGE, isValidPhone } from '@/utils/phone'

// Las reglas de AddressSerializer, con sus mismos mensajes
const schema = z.object({
  recipient_name: z.string().trim().min(1, 'Escribe quién recibe.').max(LARGO.destinatario),
  recipient_phone: z
    .string()
    .trim()
    .min(1, 'Escribe el teléfono de quien recibe.')
    .refine(isValidPhone, PHONE_MESSAGE),
  municipality: z.string().min(1, 'Elige un municipio de la lista.'),
  address_line: z.string().trim().min(1, 'Escribe la dirección.').max(LARGO.direccion),
  neighborhood: z.string().trim().max(LARGO.barrio),
  instructions: z.string().trim().max(LARGO.indicaciones),
  is_default: z.boolean(),
})

const VACIA: AddressInput = {
  recipient_name: '',
  recipient_phone: '',
  municipality: '',
  address_line: '',
  neighborhood: '',
  instructions: '',
  is_default: false,
}

/** Agregar o editar una dirección de «Mis direcciones». La primera queda como principal. */
export function AddressForm({
  address,
  onSaved,
  onCancel,
}: {
  address?: Address
  onSaved: (address: Address) => void
  onCancel: () => void
}) {
  const queryClient = useQueryClient()
  const { register, handleSubmit, control, formState } = useForm<AddressInput>({
    resolver: zodResolver(schema),
    defaultValues: address
      ? {
          recipient_name: address.recipient_name,
          recipient_phone: address.recipient_phone,
          municipality: address.municipality,
          address_line: address.address_line,
          neighborhood: address.neighborhood,
          instructions: address.instructions,
          is_default: address.is_default,
        }
      : VACIA,
  })
  const errors = formState.errors

  const guardar = useMutation({
    mutationFn: (datos: AddressInput) => (address ? updateAddress(address.id, datos) : createAddress(datos)),
    onSuccess: async (guardada) => {
      await queryClient.invalidateQueries({ queryKey: ADDRESSES_QUERY_KEY })
      toast.success(address ? 'Guardamos los cambios de la dirección.' : 'Guardamos tu dirección.')
      onSaved(guardada)
    },
    onError: (error) => toast.error(getApiErrorMessage(error)),
  })

  const id = address ? `direccion-${address.id}` : 'direccion-nueva'
  return (
    <form
      className="grid gap-4 sm:grid-cols-2"
      aria-label={address ? 'Editar dirección' : 'Nueva dirección'}
      onSubmit={handleSubmit((datos) => guardar.mutate(datos))}
      noValidate
    >
      <FormField id={`${id}-nombre`} label="¿Quién recibe?" error={errors.recipient_name?.message}>
        <Input id={`${id}-nombre`} autoComplete="name" maxLength={LARGO.destinatario} {...register('recipient_name')} />
      </FormField>
      <FormField id={`${id}-telefono`} label="Teléfono de quien recibe" error={errors.recipient_phone?.message}>
        <Input id={`${id}-telefono`} type="tel" autoComplete="tel" maxLength={LARGO.telefonoDestinatario} {...register('recipient_phone')} />
      </FormField>
      <Controller
        control={control}
        name="municipality"
        render={({ field }) => (
          <LugarSelect id={`${id}-municipio`} value={field.value} onChange={field.onChange} error={errors.municipality?.message} />
        )}
      />
      <FormField id={`${id}-direccion`} label="Dirección" error={errors.address_line?.message} className="sm:col-span-2">
        <Input id={`${id}-direccion`} autoComplete="street-address" maxLength={LARGO.direccion} {...register('address_line')} />
      </FormField>
      <FormField id={`${id}-barrio`} label="Barrio (opcional)">
        <Input id={`${id}-barrio`} maxLength={LARGO.barrio} {...register('neighborhood')} />
      </FormField>
      <FormField id={`${id}-indicaciones`} label="Indicaciones para la entrega (opcional)" hint="Apartamento, torre, a quién preguntar…">
        <Input id={`${id}-indicaciones`} maxLength={LARGO.indicaciones} {...register('instructions')} />
      </FormField>
      <label className="flex items-center gap-2 text-sm text-text-primary sm:col-span-2">
        <input type="checkbox" className="h-4 w-4 rounded border-border text-azul focus:ring-azul" {...register('is_default')} />
        Usarla como dirección principal
      </label>
      <div className="flex gap-2 sm:col-span-2">
        <Button type="submit" disabled={guardar.isPending}>
          {guardar.isPending ? 'Guardando…' : 'Guardar dirección'}
        </Button>
        <Button type="button" variant="outline" onClick={onCancel}>
          Cancelar
        </Button>
      </div>
    </form>
  )
}
