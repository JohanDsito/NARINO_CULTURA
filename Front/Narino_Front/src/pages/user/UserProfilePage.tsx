import { useForm } from 'react-hook-form'
import { zodResolver } from '@hookform/resolvers/zod'
import { z } from 'zod'
import { useMutation, useQueryClient } from '@tanstack/react-query'
import { toast } from 'sonner'

import { updateMe, uploadAvatar } from '@/api/auth.api'
import { PageShell } from '@/components/layout/page-shell'
import { ChangePasswordSection } from '@/components/profile/change-password-section'
import { ContactSection } from '@/components/profile/contact-section'
import { DeleteAccountSection } from '@/components/profile/delete-account-section'
import { AddressesSection } from '@/components/shipping/addresses-section'
import { ProfileImageUpload } from '@/components/profile/profile-image-upload'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { ROLE_LABELS } from '@/constants/labels'
import { LARGO } from '@/constants/limites'
import { TEXTOS_PERFIL } from '@/constants/textos-perfil'
import { useAuthStore } from '@/store/authStore'
import { publicaContacto } from '@/types/auth'
import { getApiErrorMessage } from '@/utils/apiError'
import { PHONE_MESSAGE, isValidPhone } from '@/utils/phone'
import { refrescarNombreDelCreador } from '@/utils/nombreDelCreador'

const schema = z.object({
  first_name: z.string().trim().min(1, 'Escribe tu nombre para guardar los cambios'),
  // V-0035: una cuenta vieja puede no tener apellido; el aviso dice qué falta, en su campo
  last_name: z.string().trim().min(1, 'Escribe tu apellido para guardar los cambios'),
  phone: z.string().trim(),
})

type FormData = z.infer<typeof schema>

export default function UserProfilePage() {
  const user = useAuthStore((s) => s.user)
  const updateUser = useAuthStore((s) => s.updateUser)

  const {
    register,
    handleSubmit,
    reset,
    setError,
    formState: { errors, isDirty, dirtyFields },
  } = useForm<FormData>({
    resolver: zodResolver(schema),
    defaultValues: {
      first_name: user?.first_name ?? '',
      last_name: user?.last_name ?? '',
      phone: user?.phone ?? '',
    },
  })

  const queryClient = useQueryClient()
  const updateMutation = useMutation({
    mutationFn: (data: Partial<FormData>) => updateMe(data),
    onSuccess: (freshUser) => {
      updateUser(freshUser)
      // Si el nombre artístico era el de la cuenta, el servidor lo cambió también
      void refrescarNombreDelCreador(queryClient)
      reset({
        first_name: freshUser.first_name,
        last_name: freshUser.last_name,
        phone: freshUser.phone ?? '',
      })
      toast.success('Perfil actualizado correctamente')
    },
    onError: (error) => toast.error(getApiErrorMessage(error)),
  })

  const avatarMutation = useMutation({
    mutationFn: (file: File) => uploadAvatar(file),
    onSuccess: (freshUser) => {
      updateUser(freshUser)
      toast.success('Foto de perfil actualizada')
    },
    onError: (error) => toast.error(getApiErrorMessage(error)),
  })

  // El teléfono solo se envía (y se valida) si la persona lo cambió: una cuenta con un teléfono viejo fuera de la
  // regla puede guardar el resto del perfil
  const onSubmit = ({ phone, ...rest }: FormData) => {
    const phoneChanged = Boolean(dirtyFields.phone)
    if (phoneChanged && !isValidPhone(phone)) {
      setError('phone', { message: PHONE_MESSAGE })
      return
    }
    updateMutation.mutate(phoneChanged ? { ...rest, phone } : rest)
  }

  if (!user) return null

  return (
    <div className="min-h-screen pt-16">
      <PageShell title={TEXTOS_PERFIL.miPerfil} subtitle="Administra tu información personal" />

      <div className="mx-auto grid max-w-4xl gap-6 px-6 py-8 md:grid-cols-[1fr_280px]">
        <div className="space-y-8">
          {/* Info de solo lectura */}
          <div className="rounded-card border border-border bg-bg-card p-5 space-y-3">
            <div>
              <p className="font-display font-bold text-text-primary text-[18px]">
                {user.first_name} {user.last_name}
              </p>
              <p className="font-body text-text-muted text-sm">{user.email}</p>
            </div>
            <div className="flex gap-2 pt-2">
              <span className="rounded-tag bg-oro/10 text-oro font-body text-[12px] px-3 py-1">
                {ROLE_LABELS[user.role] ?? user.role}
              </span>
              {user.is_verified && (
                <span className="rounded-tag bg-selva/10 text-selva font-body text-[12px] px-3 py-1">
                  Verificado
                </span>
              )}
            </div>
          </div>

          {/* Formulario de edición */}
          <form onSubmit={handleSubmit(onSubmit)} className="space-y-5">
            <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
              <div className="space-y-1.5">
                <Label htmlFor="first_name">Nombre</Label>
                <Input id="first_name" maxLength={LARGO.nombres} {...register('first_name')} />
                {errors.first_name && (
                  <p className="font-body text-[12px] text-error">{errors.first_name.message}</p>
                )}
              </div>
              <div className="space-y-1.5">
                <Label htmlFor="last_name">Apellido</Label>
                <Input
                  id="last_name"
                  maxLength={LARGO.apellidos}
                  aria-invalid={errors.last_name ? true : undefined}
                  aria-describedby={errors.last_name ? 'last_name-error' : undefined}
                  {...register('last_name')}
                />
                {errors.last_name && (
                  <p id="last_name-error" role="alert" className="font-body text-[12px] text-error">
                    {errors.last_name.message}
                  </p>
                )}
              </div>
            </div>

            <div className="space-y-1.5">
              <Label htmlFor="phone">{TEXTOS_PERFIL.telefonoOpcional}</Label>
              <Input id="phone" type="tel" maxLength={LARGO.telefono} placeholder="+57 300 000 0000" {...register('phone')} />
              {errors.phone ? <p className="font-body text-[12px] text-error">{errors.phone.message}</p> : null}
            </div>

            <Button
              type="submit"
              variant="primary"
              className="w-full"
              disabled={!isDirty || updateMutation.isPending}
            >
              {updateMutation.isPending ? 'Guardando…' : 'Guardar cambios'}
            </Button>
          </form>

          {publicaContacto(user.role) && <ContactSection user={user} />}
          {user.role !== 'admin' && <AddressesSection />}

          <ChangePasswordSection />

          <DeleteAccountSection />
        </div>

        <ProfileImageUpload
          currentUrl={user.avatar_url || undefined}
          name={user.first_name || user.email}
          onUpload={(file) => avatarMutation.mutateAsync(file)}
          isPending={avatarMutation.isPending}
        />
      </div>
    </div>
  )
}
