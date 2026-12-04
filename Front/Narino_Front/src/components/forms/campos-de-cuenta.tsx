import type { FieldErrors, UseFormRegister } from 'react-hook-form'

import { FormField } from '@/components/forms/form-field'
import { Input } from '@/components/ui/input'
import { Select } from '@/components/ui/select'
import { LARGO } from '@/constants/limites'
import type { ValoresDeCuenta } from '@/components/forms/esquema-de-cuenta'

/** Los campos de la cuenta; `prefijo` separa los ids si hay más de un formulario en la página. */
export function CamposDeCuenta({
  register,
  errors,
  nequi,
  medio,
  prefijo = '',
}: {
  register: UseFormRegister<ValoresDeCuenta>
  errors: FieldErrors<ValoresDeCuenta>
  nequi: boolean
  /** La pregunta del medio: «¿Dónde recibes el pago?» o «¿Dónde recibes el reembolso?» */
  medio: string
  prefijo?: string
}) {
  const id = (campo: string) => `${prefijo}${campo}`
  return (
    <>
      <FormField id={id('holder_name')} label="Titular" error={errors.holder_name?.message} className="sm:col-span-2">
        <Input id={id('holder_name')} autoComplete="name" maxLength={LARGO.titularPago} {...register('holder_name')} />
      </FormField>
      <FormField id={id('document_type')} label="Tipo de documento">
        <Select id={id('document_type')} {...register('document_type')}>
          <option value="CC">Cédula de ciudadanía</option>
          <option value="CE">Cédula de extranjería</option>
          <option value="NIT">NIT</option>
          <option value="PASAPORTE">Pasaporte</option>
        </Select>
      </FormField>
      <FormField id={id('document_number')} label="Número de documento" error={errors.document_number?.message}>
        <Input id={id('document_number')} autoComplete="off" maxLength={LARGO.documentoPago} {...register('document_number')} />
      </FormField>
      <FormField id={id('method')} label={medio} className="sm:col-span-2">
        <Select id={id('method')} {...register('method')}>
          <option value="BANCO">Cuenta bancaria</option>
          <option value="NEQUI">Nequi</option>
        </Select>
      </FormField>
      {nequi ? (
        <FormField id={id('nequi_phone')} label="Celular de Nequi" error={errors.nequi_phone?.message} className="sm:col-span-2">
          <Input id={id('nequi_phone')} inputMode="numeric" autoComplete="off" maxLength={LARGO.celularNequi} {...register('nequi_phone')} />
        </FormField>
      ) : (
        <>
          <FormField id={id('bank_name')} label="Banco" error={errors.bank_name?.message}>
            <Input id={id('bank_name')} autoComplete="off" maxLength={LARGO.bancoPago} {...register('bank_name')} />
          </FormField>
          <FormField id={id('account_type')} label="Tipo de cuenta" error={errors.account_type?.message}>
            <Select id={id('account_type')} {...register('account_type')}>
              <option value="">Elige uno</option>
              <option value="AHORROS">Ahorros</option>
              <option value="CORRIENTE">Corriente</option>
            </Select>
          </FormField>
          <FormField id={id('account_number')} label="Número de cuenta" error={errors.account_number?.message} className="sm:col-span-2">
            <Input id={id('account_number')} inputMode="numeric" autoComplete="off" maxLength={LARGO.cuentaPago} {...register('account_number')} />
          </FormField>
        </>
      )}
    </>
  )
}
