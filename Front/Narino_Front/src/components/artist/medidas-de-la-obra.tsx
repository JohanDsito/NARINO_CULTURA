import { useFormContext } from 'react-hook-form'

import { FormField } from '@/components/forms'
import { Input } from '@/components/ui/input'
import type { Medidas } from '@/utils/medidas'

const CAMPOS = [
  { campo: 'height_cm', label: 'Alto (cm)' },
  { campo: 'width_cm', label: 'Ancho (cm)' },
  { campo: 'depth_cm', label: 'Fondo (cm)' },
  { campo: 'weight_kg', label: 'Peso (kg)' },
] as const

/**
 * Medidas de la obra para el envío (V-0037), dentro del formulario de la obra (con `FormProvider`). Opcionales: con
 * alto y ancho, las dimensiones se escriben solas.
 */
export function MedidasDeLaObra({ className }: { className?: string }) {
  const { register, formState } = useFormContext<Medidas>()
  const errors = formState.errors
  return (
    <fieldset className={`space-y-3 rounded-btn border border-border p-4 ${className ?? ''}`}>
      <legend className="px-1 text-sm font-medium text-text-primary">Medidas para el envío (opcional)</legend>
      <p className="text-xs text-text-secondary">
        Ayudan a empacarla y a cotizar el envío. Con alto y ancho, las dimensiones se escriben solas.
      </p>
      <div className="grid gap-3 sm:grid-cols-4">
        {CAMPOS.map(({ campo, label }) => (
          <FormField key={campo} id={campo} label={label} error={errors[campo]?.message}>
            <Input id={campo} inputMode="decimal" autoComplete="off" {...register(campo)} />
          </FormField>
        ))}
      </div>
      <label className="flex items-center gap-2 text-sm text-text-primary">
        <input type="checkbox" className="h-4 w-4 rounded border-border text-azul focus:ring-azul" {...register('is_fragile')} />
        Es frágil (vidrio, cerámica, piezas que se quiebran)
      </label>
    </fieldset>
  )
}
