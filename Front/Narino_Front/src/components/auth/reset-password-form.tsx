import { useNavigate } from 'react-router-dom'
import { useMutation } from '@tanstack/react-query'
import { useForm } from 'react-hook-form'
import { z } from 'zod'
import { zodResolver } from '@hookform/resolvers/zod'
import { toast } from 'sonner'

import { confirmPasswordReset } from '@/api/auth.api'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { PasswordInput } from '@/components/ui/password-input'
import { getApiErrorMessage } from '@/utils/apiError'
import { PASSWORD_LENGTH_MESSAGE, PASSWORD_MISMATCH_MESSAGE, passwordField } from '@/utils/passwordRules'
import { FormField } from '@/components/forms'
import { TEXTOS_CUENTA } from '@/constants/textos-cuenta'

const schema = z
  .object({
    token: z.string().trim().min(10, TEXTOS_CUENTA.codigoObligatorio),
    newPassword: passwordField,
    confirmPassword: z.string().min(1, 'Confirma tu contraseña.'),
  })
  .refine((v) => v.newPassword === v.confirmPassword, {
    message: PASSWORD_MISMATCH_MESSAGE,
    path: ['confirmPassword'],
  })

type FormValues = z.infer<typeof schema>

/**
 * Con `codigoDelEnlace` (se llegó desde el correo) el código no se muestra: va en el estado del formulario. Sin él,
 * la persona escribe el código del correo, como en la app.
 */
export function ResetPasswordForm({ codigoDelEnlace }: { codigoDelEnlace?: string }) {
  const navigate = useNavigate()

  const form = useForm<FormValues>({
    resolver: zodResolver(schema),
    defaultValues: { token: codigoDelEnlace ?? '', newPassword: '', confirmPassword: '' },
    mode: 'onTouched',
  })

  const mutation = useMutation({
    mutationFn: async (values: FormValues) =>
      await confirmPasswordReset(values.token, values.newPassword),
    onSuccess: (data) => {
      toast.success('Contraseña actualizada.', { description: data.message })
      navigate('/login', { replace: true })
    },
    onError: (err) => {
      toast.error(getApiErrorMessage(err))
    },
  })

  const {
    register,
    handleSubmit,
    formState: { errors },
  } = form

  return (
    <form
      className="space-y-4"
      onSubmit={handleSubmit((values) => mutation.mutate(values))}
      aria-label="Formulario para restablecer contraseña"
    >
      {!codigoDelEnlace && (
        <FormField id="token" label={TEXTOS_CUENTA.campoCodigo} error={errors.token?.message}>
          {/* Sin autocompletar: el navegador no lo guarda en su historial de formularios */}
          <Input id="token" autoComplete="off" spellCheck={false} {...register('token')} />
        </FormField>
      )}

      <FormField id="newPassword" label="Nueva contraseña" error={errors.newPassword?.message} hint={PASSWORD_LENGTH_MESSAGE}>
        <PasswordInput id="newPassword" autoComplete="new-password" {...register('newPassword')} />
      </FormField>

      <FormField id="confirmPassword" label="Confirmar contraseña" error={errors.confirmPassword?.message}>
        <PasswordInput id="confirmPassword" autoComplete="new-password" {...register('confirmPassword')} />
      </FormField>

      <Button type="submit" className="w-full" disabled={mutation.isPending} aria-label="Actualizar contraseña">
        {mutation.isPending ? 'Actualizando…' : 'Actualizar contraseña'}
      </Button>
    </form>
  )
}

