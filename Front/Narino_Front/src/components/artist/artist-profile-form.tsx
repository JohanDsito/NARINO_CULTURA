import { useState } from 'react'
import { useMutation, useQueryClient } from '@tanstack/react-query'
import { toast } from 'sonner'

import { createArtistProfile, updateArtistProfile } from '@/api/artists.api'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { Select } from '@/components/ui/select'
import { Textarea } from '@/components/ui/textarea'
import type { ArtistProfile, User } from '@/types'
import { PROFILE_TYPES } from '@/constants/labels'
import { LARGO } from '@/constants/limites'
import { getApiErrorMessage } from '@/utils/apiError'
import { ProfileFormCard } from '@/components/profile/profile-form-card'
import { MembersEditor, type MemberDraft } from '@/components/artist/members-editor'
import { ServicesEditor } from '@/components/artist/services-editor'

const TALLER = 'TALLER'

interface ArtistProfileFormProps {
  /** Perfil existente; `null` si el artista aún no lo ha creado. */
  profile: ArtistProfile | null
  user: User | null
}

/**
 * Formulario para crear o editar el perfil de artista. El estado se inicializa
 * una sola vez desde `profile`; el padre le pasa un `key` para reiniciarlo
 * cuando cambia el perfil (por ejemplo, después de crearlo).
 */
export function ArtistProfileForm({ profile, user }: ArtistProfileFormProps) {
  const queryClient = useQueryClient()
  const [form, setForm] = useState(() => ({
    artistic_name:
      profile?.artistic_name ?? `${user?.first_name ?? ''} ${user?.last_name ?? ''}`.trim(),
    city: profile?.city ?? '',
    discipline: profile?.discipline ?? '',
    bio: profile?.bio ?? '',
    profile_type: profile?.profile_type ?? 'INDIVIDUAL',
    contact_email: profile?.contact_email ?? '',
    contact_phone: profile?.contact_phone ?? '',
  }))
  const [services, setServices] = useState<string[]>(() => profile?.services ?? [])
  const [members, setMembers] = useState<MemberDraft[]>(() =>
    (profile?.members ?? []).map((m) => ({ name: m.name, trade: m.trade, artist_slug: m.artist?.slug ?? '' })),
  )
  const isWorkshop = form.profile_type === TALLER

  const saveMutation = useMutation({
    mutationFn: async () => {
      if (!form.artistic_name.trim()) {
        throw new Error('El nombre artístico es obligatorio.')
      }

      const cleanMembers = members.map((m) => ({
        name: m.name.trim(),
        trade: m.trade.trim(),
        artist_slug: m.artist_slug.trim(),
      }))
      if (isWorkshop && cleanMembers.some((m) => !m.name || !m.trade)) {
        throw new Error('Cada colaborador necesita nombre y oficio.')
      }

      const payload = {
        artistic_name: form.artistic_name.trim(),
        city: form.city.trim(),
        discipline: form.discipline.trim(),
        bio: form.bio.trim(),
        profile_type: form.profile_type,
        contact_email: form.contact_email.trim(),
        contact_phone: form.contact_phone.trim(),
        services,
        // Un creador individual no manda colaboradores: el backend quita los que tuviera
        ...(isWorkshop ? { members: cleanMembers } : {}),
      }

      return profile
        ? updateArtistProfile(profile.slug, payload)
        : createArtistProfile(payload)
    },
    onSuccess: async () => {
      await queryClient.invalidateQueries({ queryKey: ['artist-profile', 'me'] })
      toast.success('Perfil de artista guardado.')
    },
    onError: (error) => toast.error(getApiErrorMessage(error)),
  })

  const updateField = (field: keyof typeof form, value: string) => {
    setForm((current) => ({ ...current, [field]: value }))
  }

  return (
    <ProfileFormCard isEditing={Boolean(profile)} isPending={saveMutation.isPending} onSubmit={() => saveMutation.mutate()}>
          <div className="space-y-1">
            <Label htmlFor="artisticName">Nombre artístico</Label>
            <Input
              id="artisticName"
              maxLength={LARGO.nombreArtistico}
              value={form.artistic_name}
              onChange={(event) => updateField('artistic_name', event.target.value)}
            />
          </div>
          <div className="space-y-1">
            <Label htmlFor="city">Ciudad</Label>
            <Input
              id="city"
              maxLength={LARGO.municipio}
              value={form.city}
              onChange={(event) => updateField('city', event.target.value)}
            />
          </div>
          <div className="space-y-1 md:col-span-2">
            <Label htmlFor="discipline">Disciplina</Label>
            <Input
              id="discipline"
              maxLength={LARGO.disciplina}
              value={form.discipline}
              onChange={(event) => updateField('discipline', event.target.value)}
              placeholder="Música, pintura, artesanía..."
            />
          </div>
          <div className="space-y-1 md:col-span-2">
            <Label htmlFor="bio">Biografía</Label>
            <Textarea
              id="bio"
              maxLength={LARGO.biografia}
              rows={5}
              value={form.bio}
              onChange={(event) => updateField('bio', event.target.value)}
            />
          </div>
          <div className="space-y-1">
            <Label htmlFor="contactEmail">Correo de contacto</Label>
            <Input
              id="contactEmail"
              type="email"
              value={form.contact_email}
              onChange={(event) => updateField('contact_email', event.target.value)}
              placeholder="Se muestra en tu perfil público"
            />
          </div>
          <div className="space-y-1">
            <Label htmlFor="contactPhone">Teléfono de contacto</Label>
            <Input
              id="contactPhone"
              maxLength={LARGO.telefono}
              type="tel"
              value={form.contact_phone}
              onChange={(event) => updateField('contact_phone', event.target.value)}
              placeholder="+57 300 123 4567"
            />
          </div>
          <ServicesEditor value={services} onChange={setServices} />
          <div className="space-y-1 md:col-span-2">
            <Label htmlFor="profileType">Tipo de perfil</Label>
            <Select
              id="profileType"
              value={form.profile_type}
              onChange={(event) => updateField('profile_type', event.target.value)}
            >
              {Object.entries(PROFILE_TYPES).map(([value, label]) => (
                <option key={value} value={value}>
                  {label}
                </option>
              ))}
            </Select>
          </div>
          {isWorkshop && <MembersEditor value={members} onChange={setMembers} />}
    </ProfileFormCard>
  )
}
