import { useState } from 'react'
import { Link } from 'react-router-dom'
import { Music, Save } from 'lucide-react'

import { Button } from '@/components/ui/button'
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { Select } from '@/components/ui/select'
import { Textarea } from '@/components/ui/textarea'
import { ROUTES } from '@/constants/routes'
import { LARGO } from '@/constants/limites'
import { WORK_TYPE_OPTIONS, type WorkForm, type WorkType } from './musical-work-form'

/** Campo de texto de una línea del formulario (etiqueta + input, a todo el ancho). */
function TextField({
  id,
  label,
  placeholder,
  value,
  onChange,
}: {
  id: string
  label: string
  placeholder: string
  value: string
  onChange: (value: string) => void
}) {
  return (
    <div className="space-y-1 md:col-span-2">
      <Label htmlFor={id}>{label}</Label>
      <Input id={id} placeholder={placeholder} value={value} onChange={(e) => onChange(e.target.value)} />
    </div>
  )
}

/**
 * Página con el formulario de una obra musical, compartida por "Añadir" y "Editar". Cada página decide qué hace al
 * guardar (crear o actualizar); aquí solo viven los campos, la disposición y los botones.
 */
export function MusicalWorkEditor({
  heading,
  cardTitle,
  initial,
  submitLabel,
  isPending,
  onSubmit,
}: {
  heading: string
  cardTitle: string
  initial: WorkForm
  submitLabel: string
  isPending: boolean
  onSubmit: (form: WorkForm) => void
}) {
  const [form, setForm] = useState(initial)
  const updateField = <K extends keyof WorkForm>(field: K, value: WorkForm[K]) => {
    setForm((current) => ({ ...current, [field]: value }))
  }

  return (
    <div className="min-h-screen pt-16">
      <div className="mx-auto flex w-full max-w-3xl flex-col gap-6 px-6 py-8 md:px-10">
        <section className="flex flex-col gap-4 md:flex-row md:items-end md:justify-between">
          <div>
            <p className="text-sm font-medium text-text-secondary">Panel del músico</p>
            <h1 className="text-3xl font-semibold tracking-tight text-text-primary">{heading}</h1>
          </div>
          <Button asChild variant="outline">
            <Link to={ROUTES.DASHBOARD.MUSICIAN.WORKS}>← Volver a mis obras</Link>
          </Button>
        </section>

        <Card>
          <CardHeader>
            <CardTitle className="flex items-center gap-2 text-lg">
              <Music size={18} />
              {cardTitle}
            </CardTitle>
          </CardHeader>
          <CardContent>
            <form className="grid gap-4 md:grid-cols-2">
              <div className="space-y-1 md:col-span-2">
                <Label htmlFor="title">Título *</Label>
                <Input
                  id="title"
                  maxLength={LARGO.tituloObraMusical}
                  value={form.title}
                  onChange={(e) => updateField('title', e.target.value)}
                  placeholder="Nombre de la canción, video o podcast"
                />
              </div>

              <div className="space-y-1">
                <Label htmlFor="workType">Tipo de obra</Label>
                <Select
                  id="workType"
                  value={form.work_type}
                  onChange={(e) => updateField('work_type', e.target.value as WorkType)}
                >
                  {WORK_TYPE_OPTIONS.map(([value, label]) => (
                    <option key={value} value={value}>
                      {label}
                    </option>
                  ))}
                </Select>
              </div>

              <div className="space-y-1">
                <Label htmlFor="releaseDate">Fecha de lanzamiento</Label>
                <Input
                  id="releaseDate"
                  type="date"
                  value={form.release_date}
                  onChange={(e) => updateField('release_date', e.target.value)}
                />
              </div>

              <TextField
                id="youtube"
                label="URL de YouTube"
                placeholder="https://youtube.com/watch?v=..."
                value={form.youtube_url}
                onChange={(v) => updateField('youtube_url', v)}
              />
              <TextField
                id="spotify"
                label="URL de Spotify"
                placeholder="https://open.spotify.com/track/..."
                value={form.spotify_track_url}
                onChange={(v) => updateField('spotify_track_url', v)}
              />
              <TextField
                id="soundcloud"
                label="Embed de SoundCloud"
                placeholder="https://soundcloud.com/..."
                value={form.soundcloud_embed}
                onChange={(v) => updateField('soundcloud_embed', v)}
              />

              <div className="space-y-1 md:col-span-2">
                <Label htmlFor="description">Descripción</Label>
                <Textarea
                  id="description"
                  maxLength={LARGO.descripcionObraMusical}
                  rows={4}
                  placeholder="Cuéntanos sobre esta obra..."
                  value={form.description}
                  onChange={(e) => updateField('description', e.target.value)}
                />
              </div>

              <div className="flex items-center gap-3 md:col-span-2">
                <Button type="button" className="gap-2" disabled={isPending} onClick={() => onSubmit(form)}>
                  <Save size={16} />
                  {isPending ? 'Guardando...' : submitLabel}
                </Button>
                <Button asChild variant="outline">
                  <Link to={ROUTES.DASHBOARD.MUSICIAN.WORKS}>Cancelar</Link>
                </Button>
              </div>
            </form>
          </CardContent>
        </Card>
      </div>
    </div>
  )
}
