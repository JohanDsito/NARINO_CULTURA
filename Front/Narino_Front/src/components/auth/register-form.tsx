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
import { FormField } from '@/components/forms'
import { LARGO } from '@/constants/limites'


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
        <FormField id="firstName" label="Nombre" error={errors.firstName?.message}>
          <Input id="firstName" maxLength={LARGO.nombres} autoComplete="given-name" {...register('firstName')} />
        </FormField>
        <FormField id="lastName" label="Apellido" error={errors.lastName?.message}>
          <Input id="lastName" maxLength={LARGO.apellidos} autoComplete="family-name" {...register('lastName')} />
        </FormField>
      </div>

      <FormField id="email" label="Correo electrónico" error={errors.email?.message}>
        <Input id="email" type="email" maxLength={LARGO.correo} autoComplete="email" {...register('email')} />
      </FormField>

      <FormField id="password" label="Contraseña" error={errors.password?.message} hint={PASSWORD_LENGTH_MESSAGE}>
        <Input
          id="password"
          type="password"
          autoComplete="new-password"
          maxLength={PASSWORD_MAX_LENGTH}
          {...register('password')}
        />
      </FormField>

      <FormField id="confirmPassword" label="Confirmar contraseña">
        <Input
          id="confirmPassword"
          type="password"
          autoComplete="new-password"
          maxLength={PASSWORD_MAX_LENGTH}
          {...register('confirmPassword')}
        />
      </FormField>

      {errors.confirmPassword?.message === PASSWORD_MISMATCH_MESSAGE ? (
        <div
          role="alert"
          className="rounded-md border border-tomate/40 bg-tomate-tint px-3 py-2 text-xs font-medium text-tomate"
        >
          {PASSWORD_MISMATCH_MESSAGE}
        </div>
      ) : null}

      <div className="grid gap-3 sm:grid-cols-2">
        <FormField id="role" label="Tipo de usuario" error={errors.role?.message}>
          <Select id="role" {...register('role')} aria-label="Seleccionar tipo de usuario">
            <option value="buyer">Comprador</option>
            <option value="artist">Artista</option>
          </Select>
        </FormField>
        <FormField id="phone" label="Teléfono (opt.)" error={errors.phone?.message}>
          <Input id="phone" type="tel" maxLength={LARGO.telefono} autoComplete="tel" {...register('phone')} />
        </FormField>
      </div>

      {role === 'artist' ? (
        <div className="rounded-lg border border-tierra/20 bg-tierra-pale/20 p-3">
          <p className="mb-2 text-xs font-semibold text-tierra">Información de artista</p>
          <div className="grid gap-3 sm:grid-cols-2">
            <FormField id="artisticName" label="Nombre artístico*" error={errors.artisticName?.message} className="sm:col-span-2">
              <Input id="artisticName" maxLength={LARGO.nombreArtistico} {...register('artisticName')} />
            </FormField>
            <FormField id="discipline" label="Categoría (opt.)">
              <Input id="discipline" maxLength={LARGO.disciplina} {...register('discipline')} />
            </FormField>
            <FormField id="city" label="Ciudad*" error={errors.city?.message}>
              <Input id="city" maxLength={LARGO.municipio} {...register('city')} />
            </FormField>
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
