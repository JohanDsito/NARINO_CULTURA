import { useForm } from 'react-hook-form'
import { zodResolver } from '@hookform/resolvers/zod'
import { useMutation } from '@tanstack/react-query'
import { toast } from 'sonner'
import { z } from 'zod'

import { changePassword } from '@/api/auth.api'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { useAuthStore } from '@/store/authStore'
import { getApiErrorMessage } from '@/utils/apiError'
import {
  PASSWORD_HINT_MESSAGE,
  PASSWORD_LENGTH_MESSAGE,
  PASSWORD_MAX_LENGTH,
  PASSWORD_MISMATCH_MESSAGE,
  passwordField,
} from '@/utils/passwordRules'

const schema = z
  .object({
    currentPassword: z.string().min(1, 'Ingresa tu contraseña actual.'),
    newPassword: passwordField,
    confirmPassword: z.string(),
  })
  .refine((v) => v.newPassword === v.confirmPassword, {
    message: PASSWORD_MISMATCH_MESSAGE,
    path: ['confirmPassword'],
  })

type FormData = z.infer<typeof schema>

const EMPTY: FormData = { currentPassword: '', newPassword: '', confirmPassword: '' }

/**
 * Cambio de contraseña del perfil. El backend cierra todas las sesiones anteriores (refresh y access) y devuelve
 * tokens nuevos: se guardan para que este dispositivo conserve la sesión, y se limpia el formulario.
 */
export function ChangePasswordSection() {
  const {
    register,
    handleSubmit,
    reset,
    formState: { errors },
  } = useForm<FormData>({ resolver: zodResolver(schema), defaultValues: EMPTY })

  const mutation = useMutation({
    mutationFn: async (values: FormData) => {
      const result = await changePassword(values.currentPassword, values.newPassword)
      // Se guardan de inmediato: los tokens anteriores ya no valen
      useAuthStore.getState().setTokens(result.access, result.refresh)
      return result
    },
    onSuccess: () => {
      reset(EMPTY)
      toast.success('Contraseña actualizada correctamente.')
    },
    // 400: "La contraseña actual no es correcta." (detail) o el error de validación del campo
    onError: (error) => toast.error(getApiErrorMessage(error)),
  })

  return (
    <section aria-labelledby="change-password-title" className="rounded-card border border-border p-5">
      <h2 id="change-password-title" className="font-display text-[16px] font-bold text-text-primary">
        Cambiar contraseña
      </h2>
      <form onSubmit={handleSubmit((values) => mutation.mutate(values))} className="mt-4 space-y-4" noValidate>
        <div className="space-y-1.5">
          <Label htmlFor="current-password">Contraseña actual</Label>
          <Input id="current-password" type="password" autoComplete="current-password" {...register('currentPassword')} />
          {errors.currentPassword && (
            <p className="font-body text-[12px] text-error">{errors.currentPassword.message}</p>
          )}
        </div>

        <div className="space-y-1.5">
          <Label htmlFor="new-password">Nueva contraseña</Label>
          <Input
            id="new-password"
            type="password"
            autoComplete="new-password"
            maxLength={PASSWORD_MAX_LENGTH}
            {...register('newPassword')}
          />
          {errors.newPassword ? (
            <p className="font-body text-[12px] text-error">{errors.newPassword.message}</p>
          ) : (
            <div className="space-y-0.5 font-body text-[12px] text-text-secondary">
              <p>{PASSWORD_LENGTH_MESSAGE}</p>
              <p>{PASSWORD_HINT_MESSAGE}</p>
            </div>
          )}
        </div>

        <div className="space-y-1.5">
          <Label htmlFor="confirm-new-password">Confirmar nueva contraseña</Label>
          <Input
            id="confirm-new-password"
            type="password"
            autoComplete="new-password"
            maxLength={PASSWORD_MAX_LENGTH}
            {...register('confirmPassword')}
          />
          {errors.confirmPassword && (
            <p className="font-body text-[12px] text-error">{errors.confirmPassword.message}</p>
          )}
        </div>

        <Button type="submit" variant="primary" className="w-full" disabled={mutation.isPending}>
          {mutation.isPending ? 'Actualizando…' : 'Cambiar contraseña'}
        </Button>
      </form>
    </section>
  )
}
