import { useState } from 'react'
import { Link } from 'react-router-dom'
import { useMutation } from '@tanstack/react-query'
import { useForm, useWatch } from 'react-hook-form'
import { z } from 'zod'
import { zodResolver } from '@hookform/resolvers/zod'
import { toast } from 'sonner'

import { register as registerApi } from '@/api/auth.api'
import type { Role } from '@/types'
import { mapRoleToBackendRole } from '@/types'
import { ResendVerificationButton } from '@/components/auth/resend-verification-button'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { Select } from '@/components/ui/select'
import { getApiErrorMessage } from '@/utils/apiError'
import {
  PASSWORD_LENGTH_MESSAGE,
  PASSWORD_MAX_LENGTH,
  PASSWORD_MISMATCH_MESSAGE,
  passwordField,
} from '@/utils/passwordRules'
import { PHONE_MESSAGE, isValidPhone } from '@/utils/phone'
import { setPendingArtistProfile } from '@/utils/pendingArtistProfile'


// Nombre y apellido: los dos obligatorios y de 2 caracteres como mínimo (igual que en la app)
const NAME_MIN_MESSAGE = 'El nombre debe tener al menos 2 caracteres.'
const LAST_NAME_MIN_MESSAGE = 'El apellido debe tener al menos 2 caracteres.'

const schema = z
  .object({
    email: z.string().email('Ingresa un email válido.'),
    password: passwordField,
    confirmPassword: passwordField,
    firstName: z.string().trim().min(2, NAME_MIN_MESSAGE),
    lastName: z.string().trim().min(2, LAST_NAME_MIN_MESSAGE),
    role: z.enum(['buyer', 'artist'] as const satisfies readonly Role[], {
      message: 'Selecciona un tipo de usuario.',
    }),
    phone: z.string().refine(isValidPhone, PHONE_MESSAGE).optional(),
    avatarUrl: z.string().url('Debe ser una URL válida.').optional().or(z.literal('')),
    artisticName: z.string().optional(),
    discipline: z.string().optional(),
    city: z.string().optional(),
    termsAccepted: z.boolean().refine((value) => value, {
      message: 'Debes aceptar los términos y la política de privacidad.',
    }),
  })
  .superRefine((values, ctx) => {
    if (values.password !== values.confirmPassword) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        message: PASSWORD_MISMATCH_MESSAGE,
        path: ['confirmPassword'],
      })
    }

    if (values.role === 'artist') {
      if (!values.artisticName?.trim()) {
        ctx.addIssue({
          code: z.ZodIssueCode.custom,
          message: 'El nombre artístico es obligatorio.',
          path: ['artisticName'],
        })
      }
      if (!values.city?.trim()) {
        ctx.addIssue({
          code: z.ZodIssueCode.custom,
          message: 'La ciudad es obligatoria.',
          path: ['city'],
        })
      }
    }
  })

type FormValues = z.infer<typeof schema>

export function RegisterForm() {
  // Con la cuenta creada, la pantalla pasa a "revisa tu correo" y permite reenviar el enlace de verificación
  const [registered, setRegistered] = useState<{ email: string; message: string } | null>(null)

  const form = useForm<FormValues>({
    resolver: zodResolver(schema),
    defaultValues: {
      email: '',
      password: '',
      confirmPassword: '',
      firstName: '',
      lastName: '',
      role: 'buyer',
      phone: '',
      avatarUrl: '',
      artisticName: '',
      discipline: '',
      city: '',
      termsAccepted: false,
    },
    mode: 'onTouched',
  })

  const role = useWatch({ control: form.control, name: 'role' })

  const mutation = useMutation({
    mutationFn: async (values: FormValues) => {
      if (values.role === 'artist') {
        // El esquema ya exige nombre artístico y ciudad no vacíos cuando el rol es artista
        const artistic_name = values.artisticName!.trim()
        const discipline = values.discipline?.trim() || undefined
        const city = values.city!.trim()
        setPendingArtistProfile({ artistic_name, discipline, city })
      }

      return await registerApi({
        email: values.email,
        password: values.password,
        first_name: values.firstName,
        last_name: values.lastName,
        phone: values.phone?.trim() || undefined,
        role: mapRoleToBackendRole(values.role),
        accept_privacy_policy: values.termsAccepted,
      })
    },
    onSuccess: (data, values) => {
      toast.success('Registro exitoso.', { description: data.message })
      setRegistered({ email: values.email, message: data.message })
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

  if (registered) {
    return (
      <div className="space-y-4 text-center" role="status">
        <h4 className="text-lg font-extrabold text-text-primary">Cuenta creada</h4>
        <p className="text-sm text-text-secondary">
          {registered.message}
        </p>
        <ResendVerificationButton email={registered.email} />
        <Button asChild className="w-full">
          <Link to="/login">Ir a iniciar sesión</Link>
        </Button>
      </div>
    )
  }

  return (
    <form
      className="space-y-3"
      onSubmit={handleSubmit(
        (values) => mutation.mutate(values),
        (formErrors) => {
          if (formErrors.confirmPassword?.message === PASSWORD_MISMATCH_MESSAGE) {
            toast.error(PASSWORD_MISMATCH_MESSAGE)
          }
        },
      )}
      aria-label="Formulario de registro"
    >
      <div className="grid gap-3 sm:grid-cols-2">
        <div className="space-y-1">
          <Label htmlFor="firstName" className="text-xs font-medium">Nombre</Label>
          <Input id="firstName" autoComplete="given-name" {...register('firstName')} />
          {errors.firstName ? (
            <p className="text-xs text-error">{errors.firstName.message}</p>
          ) : null}
        </div>
        <div className="space-y-1">
          <Label htmlFor="lastName" className="text-xs font-medium">Apellido</Label>
          <Input id="lastName" autoComplete="family-name" {...register('lastName')} />
          {errors.lastName ? (
            <p className="text-xs text-error">{errors.lastName.message}</p>
          ) : null}
        </div>
      </div>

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
          autoComplete="new-password"
          maxLength={PASSWORD_MAX_LENGTH}
          {...register('password')}
        />
        {errors.password ? (
          <p className="text-xs text-error">{errors.password.message}</p>
        ) : (
          <p className="text-xs text-text-secondary">{PASSWORD_LENGTH_MESSAGE}</p>
        )}
      </div>

      <div className="space-y-1">
        <Label htmlFor="confirmPassword" className="text-xs font-medium">Confirmar contraseña</Label>
        <Input
          id="confirmPassword"
          type="password"
          autoComplete="new-password"
          maxLength={PASSWORD_MAX_LENGTH}
          {...register('confirmPassword')}
        />
      </div>

      {errors.confirmPassword?.message === PASSWORD_MISMATCH_MESSAGE ? (
        <div
          role="alert"
          className="rounded-md border border-tomate/40 bg-tomate-tint px-3 py-2 text-xs font-medium text-tomate"
        >
          {PASSWORD_MISMATCH_MESSAGE}
        </div>
      ) : null}

      <div className="grid gap-3 sm:grid-cols-2">
        <div className="space-y-1">
          <Label htmlFor="role" className="text-xs font-medium">Tipo de usuario</Label>
          <Select id="role" {...register('role')} aria-label="Seleccionar tipo de usuario">
            <option value="buyer">Comprador</option>
            <option value="artist">Artista</option>
          </Select>
          {errors.role ? <p className="text-xs text-error">{errors.role.message}</p> : null}
        </div>
        <div className="space-y-1">
          <Label htmlFor="phone" className="text-xs font-medium">Teléfono (opt.)</Label>
          <Input id="phone" type="tel" autoComplete="tel" {...register('phone')} />
          {errors.phone ? <p className="text-xs text-error">{errors.phone.message}</p> : null}
        </div>
      </div>

      {role === 'artist' ? (
        <div className="rounded-lg border border-tierra/20 bg-tierra-pale/20 p-3">
          <p className="mb-2 text-xs font-semibold text-tierra">Información de artista</p>
          <div className="grid gap-3 sm:grid-cols-2">
            <div className="space-y-1 sm:col-span-2">
              <Label htmlFor="artisticName" className="text-xs font-medium">Nombre artístico*</Label>
              <Input id="artisticName" {...register('artisticName')} />
              {errors.artisticName ? (
                <p className="text-xs text-error">{errors.artisticName.message}</p>
              ) : null}
            </div>
            <div className="space-y-1">
              <Label htmlFor="discipline" className="text-xs font-medium">Categoría (opt.)</Label>
              <Input id="discipline" {...register('discipline')} />
            </div>
            <div className="space-y-1">
              <Label htmlFor="city" className="text-xs font-medium">Ciudad*</Label>
              <Input id="city" {...register('city')} />
              {errors.city ? (
                <p className="text-xs text-error">{errors.city.message}</p>
              ) : null}
            </div>
          </div>
        </div>
      ) : null}

      <div className="space-y-1">
        <label className="flex items-start gap-2 text-xs leading-5 text-text-secondary">
          <input
            type="checkbox"
            className="mt-1 h-4 w-4 rounded border-border text-tierra focus:ring-tierra"
            {...register('termsAccepted')}
          />
          <span>
            Acepto los términos y la{' '}
            <Link to="/privacidad" target="_blank" rel="noreferrer" className="underline hover:text-text-primary">
              política de privacidad
              <span className="sr-only"> (se abre en otra pestaña)</span>
            </Link>
            .
          </span>
        </label>
        {errors.termsAccepted ? (
          <p className="text-xs text-error">{errors.termsAccepted.message}</p>
        ) : null}
      </div>

      <Button type="submit" className="w-full mt-4" disabled={mutation.isPending} aria-label="Crear cuenta">
        {mutation.isPending ? 'Creando…' : 'Crear cuenta'}
      </Button>
    </form>
  )
}
