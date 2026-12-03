import { useState } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { Link } from 'react-router-dom'
import { toast } from 'sonner'

import {
  createMusicianProfile,
  getMusicGenres,
  updateMusicianProfile,
} from '@/api/musicians.api'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { Select } from '@/components/ui/select'
import { Textarea } from '@/components/ui/textarea'
import { AGGREGATION_TYPE_LABELS } from '@/constants/labels'
import { LARGO } from '@/constants/limites'
import { ROUTES } from '@/constants/routes'
import { TEXTOS_PERFIL } from '@/constants/textos-perfil'
import type { AggregationType, MusicianProfile, User } from '@/types'
import { getApiErrorMessage } from '@/utils/apiError'
import { enlaceValido, normalizarEnlace } from '@/utils/enlaces'
import { ProfileFormCard } from '@/components/profile/profile-form-card'

const AGGREGATION_OPTIONS = Object.entries(AGGREGATION_TYPE_LABELS) as [AggregationType, string][]

interface MusicianProfileFormProps {
  /** Perfil existente; `null` si el músico aún no lo ha creado. */
  profile: MusicianProfile | null
  user: User | null
}

function formFromProfile(profile: MusicianProfile | null, user: User | null) {
  return {
    artistic_name:
      profile?.artistic_name ?? `${user?.first_name ?? ''} ${user?.last_name ?? ''}`.trim(),
    aggregation_type: (profile?.aggregation_type ?? 'SOLISTA') as AggregationType,
    city: profile?.city ?? '',
    region: profile?.region ?? '',
    bio: profile?.bio ?? '',
    ...Object.fromEntries(CAMPOS_DE_CONTACTO.map(({ campo }) => [campo, profile?.[campo] ?? ''])),
    genre_ids: profile?.genres.map((g) => g.id) ?? [],
  } as Record<CampoDeContacto, string> & {
    artistic_name: string
    aggregation_type: AggregationType
    city: string
    region: string
    bio: string
    genre_ids: number[]
  }
}

type CampoDeContacto = 'spotify_url' | 'soundcloud_url' | 'apple_music_url'

/**
 * Las plataformas de música del perfil musical. El teléfono y los demás enlaces se escriben una sola vez, en «Contacto
 * y redes» de la cuenta (V-0035). Los textos y la validación son los mismos en la app (`docs/GLOSARIO.md`), y los
 * enlaces aceptan la dirección sin `https://`.
 */
const CAMPOS_DE_CONTACTO: { campo: CampoDeContacto; label: string; placeholder: string }[] = [
  { campo: 'spotify_url', label: 'Spotify', placeholder: 'https://open.spotify.com/...' },
  { campo: 'soundcloud_url', label: 'SoundCloud', placeholder: 'https://soundcloud.com/...' },
  { campo: 'apple_music_url', label: 'Apple Music', placeholder: 'https://music.apple.com/...' },
]

/** Valor que se envía (con `https://`) o el mensaje si no es un enlace válido. */
function revisar(texto: string): { valor: string; error?: string } {
  const enlace = normalizarEnlace('', texto.trim())
  return enlaceValido(enlace) ? { valor: enlace } : { valor: texto.trim(), error: TEXTOS_PERFIL.revisaElEnlace }
}

/**
 * Formulario para crear o editar el perfil de músico. El estado se inicializa
 * una sola vez; el padre le pasa un `key` para reiniciarlo cuando cambia el perfil.
 */
export function MusicianProfileForm({ profile, user }: MusicianProfileFormProps) {
  const queryClient = useQueryClient()
  const [form, setForm] = useState(() => formFromProfile(profile, user))

  const genresQuery = useQuery({
    queryKey: ['music-genres'],
    queryFn: () => getMusicGenres(),
    staleTime: Infinity,
  })
  const availableGenres = genresQuery.data ?? []

  const [errores, setErrores] = useState<Partial<Record<CampoDeContacto, string>>>({})

  const saveMutation = useMutation({
    mutationFn: async () => {
      if (!form.artistic_name.trim()) {
        throw new Error('El nombre artístico es obligatorio.')
      }
      const revisados = CAMPOS_DE_CONTACTO.map(({ campo }) => [campo, revisar(form[campo])] as const)
      const conError = revisados.filter(([, r]) => r.error)
      setErrores(Object.fromEntries(conError.map(([campo, r]) => [campo, r.error])))
      if (conError.length > 0) throw new Error(conError[0][1].error)
      const payload = {
        artistic_name: form.artistic_name.trim(),
        aggregation_type: form.aggregation_type,
        city: form.city.trim(),
        region: form.region.trim(),
        bio: form.bio.trim(),
        ...Object.fromEntries(revisados.map(([campo, r]) => [campo, r.valor])),
        genre_ids: form.genre_ids,
      }
      return profile
        ? updateMusicianProfile(profile.slug, payload)
        : createMusicianProfile(payload)
    },
    onSuccess: async () => {
      await queryClient.invalidateQueries({ queryKey: ['musician-profile', 'me'] })
      toast.success('Perfil de músico guardado.')
    },
    onError: (error) => toast.error(getApiErrorMessage(error)),
  })

  const updateField = <K extends keyof typeof form>(field: K, value: (typeof form)[K]) => {
    setForm((current) => ({ ...current, [field]: value }))
  }

  const toggleGenre = (id: number) => {
    setForm((current) => ({
      ...current,
      genre_ids: current.genre_ids.includes(id)
        ? current.genre_ids.filter((g) => g !== id)
        : [...current.genre_ids, id],
    }))
  }

  const campoDeContacto = ({ campo, label, placeholder }: (typeof CAMPOS_DE_CONTACTO)[number]) => (
    <div key={campo} className="space-y-1">
      <Label htmlFor={campo}>{label}</Label>
      <Input
        id={campo}
        type="text"
        inputMode="url"
        maxLength={LARGO.enlace}
        placeholder={placeholder}
        value={form[campo]}
        aria-invalid={errores[campo] ? true : undefined}
        aria-describedby={errores[campo] ? `${campo}-error` : undefined}
        onChange={(e) => updateField(campo, e.target.value)}
      />
      {errores[campo] && (
        <p id={`${campo}-error`} className="font-body text-[12px] text-error">
          {errores[campo]}
        </p>
      )}
    </div>
  )

  return (
    <ProfileFormCard
      isEditing={Boolean(profile)}
      isPending={saveMutation.isPending}
      onSubmit={() => saveMutation.mutate()}
      validaSusCampos
    >
          <div className="space-y-1">
            <Label htmlFor="artisticName">Nombre artístico</Label>
            <Input
              id="artisticName"
              maxLength={LARGO.nombreMusico}
              value={form.artistic_name}
              onChange={(e) => updateField('artistic_name', e.target.value)}
            />
          </div>

          <div className="space-y-1">
            <Label htmlFor="aggregationType">Tipo de agrupación</Label>
            <Select
              id="aggregationType"
              value={form.aggregation_type}
              onChange={(e) =>
                updateField('aggregation_type', e.target.value as AggregationType)
              }
            >
              {AGGREGATION_OPTIONS.map(([value, label]) => (
                <option key={value} value={value}>
                  {label}
                </option>
              ))}
            </Select>
          </div>

          <div className="space-y-1">
            <Label htmlFor="city">Ciudad</Label>
            <Input
              id="city"
              maxLength={LARGO.ciudadMusico}
              value={form.city}
              onChange={(e) => updateField('city', e.target.value)}
            />
          </div>

          <div className="space-y-1">
            <Label htmlFor="region">Región / Departamento</Label>
            <Input
              id="region"
              maxLength={LARGO.region}
              value={form.region}
              onChange={(e) => updateField('region', e.target.value)}
            />
          </div>

          <div className="space-y-1 md:col-span-2">
            <Label htmlFor="bio">Biografía</Label>
            <Textarea
              id="bio"
              maxLength={LARGO.biografia}
              rows={4}
              value={form.bio}
              onChange={(e) => updateField('bio', e.target.value)}
            />
          </div>

          <fieldset className="grid gap-4 md:col-span-2 md:grid-cols-2">
            <legend className="mb-2 font-display text-base font-bold text-text-primary">{TEXTOS_PERFIL.enlacesMusica}</legend>
            {CAMPOS_DE_CONTACTO.map(campoDeContacto)}
            <p className="font-body text-sm text-text-secondary md:col-span-2">
              {TEXTOS_PERFIL.contactoEnLaCuenta}{' '}
              <Link to={ROUTES.PROFILE} className="text-azul underline">
                {TEXTOS_PERFIL.contactoYRedes}
              </Link>
            </p>
          </fieldset>

          <div className="space-y-2 md:col-span-2">
            <Label>Géneros musicales</Label>
            {genresQuery.isLoading ? (
              <p className="text-xs text-text-secondary">Cargando géneros…</p>
            ) : (
              <div className="flex flex-wrap gap-2">
                {availableGenres.map((genre) => {
                  const selected = form.genre_ids.includes(genre.id)
                  return (
                    <button
                      key={genre.id}
                      type="button"
                      onClick={() => toggleGenre(genre.id)}
                      className={[
                        'flex items-center gap-1.5 rounded-full border px-3 py-1 text-xs font-medium transition-colors',
                        selected
                          ? 'border-tierra bg-tierra text-on-tierra'
                          : 'border-border bg-bg text-text-primary hover:border-tierra/60 hover:bg-tierra/5',
                      ].join(' ')}
                    >
                      {genre.icon && <span>{genre.icon}</span>}
                      {genre.name}
                    </button>
                  )
                })}
              </div>
            )}
            {form.genre_ids.length > 0 && (
              <p className="text-xs text-text-secondary">
                {form.genre_ids.length} género{form.genre_ids.length !== 1 ? 's' : ''} seleccionado{form.genre_ids.length !== 1 ? 's' : ''}
              </p>
            )}
          </div>

    </ProfileFormCard>
  )
}
