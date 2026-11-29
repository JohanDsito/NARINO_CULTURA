import { useState } from 'react'
import { useLocation, useNavigate } from 'react-router-dom'
import { useMutation } from '@tanstack/react-query'
import { useForm } from 'react-hook-form'
import { z } from 'zod'
import { zodResolver } from '@hookform/resolvers/zod'
import { toast } from 'sonner'

import { login } from '@/api/auth.api'
import { createArtistProfile } from '@/api/artists.api'
import { ResendVerificationButton } from '@/components/auth/resend-verification-button'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { useAuthStore } from '@/store/authStore'
import { getApiErrorMessage, isEmailNotVerifiedError } from '@/utils/apiError'
import {
  clearPendingArtistProfile,
  getPendingArtistProfile,
} from '@/utils/pendingArtistProfile'
import { getArtistDashboardPath } from '@/utils/artistDiscipline'

const schema = z.object({
  email: z.string().email('Ingresa un email válido.'),
  password: z.string().min(1, 'La contraseña es obligatoria.'),
})

type FormValues = z.infer<typeof schema>

function getRedirectPathByRole(role: string, userId?: string) {
  switch (role) {
    case 'admin':
      return '/admin/dashboard'
    case 'artist':
      return userId ? getArtistDashboardPath(userId) : '/dashboard'
    case 'cultural_manager':
      return '/events'
    case 'buyer':
      return '/marketplace'
    default:
      return '/'
  }
}

export function LoginForm() {
  const navigate = useNavigate()
  const location = useLocation()

  const setAuth = useAuthStore((s) => s.setAuth)
  // Correo que el servidor rechazó por no estar verificado: ofrece reenviar el enlace
  const [unverifiedEmail, setUnverifiedEmail] = useState<string | null>(null)

  const form = useForm<FormValues>({
    resolver: zodResolver(schema),
    defaultValues: { email: '', password: '' },
    mode: 'onTouched',
  })

  const mutation = useMutation({
    mutationFn: async (values: FormValues) => {
      setUnverifiedEmail(null)
      const response = await login(values)
      setAuth(response.user, response.tokens.access, response.tokens.refresh)
      const pendingArtist = getPendingArtistProfile()
      if (response.user.role === 'artist' && pendingArtist) {
        try {
          await createArtistProfile(pendingArtist)
          toast.success('Perfil de artista creado.')
        } catch {
          toast.message('Perfil de artista', {
            description: 'No fue posible crear el perfil automáticamente. Puedes completarlo luego.',
          })
        } finally {
          clearPendingArtistProfile()
        }
      }
      return response.user
    },
    onSuccess: (user) => {
      toast.success('Bienvenido/a.')
      const from = (location.state as { from?: string } | null)?.from
      navigate(from ?? getRedirectPathByRole(user.role, user.id), { replace: true })
    },
    onError: (err, values) => {
      if (isEmailNotVerifiedError(err)) setUnverifiedEmail(values.email)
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
      aria-label="Formulario de inicio de sesión"
    >
      <div className="space-y-1">
        <Label htmlFor="email" className="text-xs font-medium">Correo electrónico</Label>
        <Input id="email" type="email" autoComplete="email" {...register('email')} />
        {errors.email ? <p className="text-xs text-error">{errors.email.message}</p> : null}
      </div>

      <div className="space-y-1">
        <Label htmlFor="password" className="text-xs font-medium">Contraseña</Label>
        <Input
          id="password"
          type="password"
          autoComplete="current-password"
          {...register('password')}
        />
        {errors.password ? (
          <p className="text-xs text-error">{errors.password.message}</p>
        ) : null}
      </div>

      <Button type="submit" className="w-full mt-6" disabled={mutation.isPending} aria-label="Iniciar sesión">
        {mutation.isPending ? 'Iniciando sesión…' : 'Iniciar sesión'}
      </Button>

      {unverifiedEmail ? (
        <div className="space-y-2 rounded-md border border-border p-3">
          <p className="text-xs text-text-secondary">
            Tu correo aún no está verificado. Revisa tu bandeja o pide un enlace nuevo.
          </p>
          <ResendVerificationButton email={unverifiedEmail} />
        </div>
      ) : null}
    </form>
  )
}
