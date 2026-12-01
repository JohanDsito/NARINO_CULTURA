import { Plus, Trash2 } from 'lucide-react'

import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { LARGO } from '@/constants/limites'

export const MEMBERS_MAX = 30

export interface MemberDraft {
  name: string
  trade: string
  /** Enlace del perfil del colaborador en la plataforma (su slug); vacío si no tiene. */
  artist_slug: string
}

/** Colaboradores de un taller o agrupación (RF41): nombre, oficio y, si lo tiene, el enlace de su perfil. */
export function MembersEditor({ value, onChange }: { value: MemberDraft[]; onChange: (next: MemberDraft[]) => void }) {
  const update = (index: number, field: keyof MemberDraft, text: string) =>
    onChange(value.map((member, i) => (i === index ? { ...member, [field]: text } : member)))

  return (
    <fieldset className="space-y-3 md:col-span-2">
      <legend className="text-sm font-medium text-text-primary">Colaboradores del taller</legend>
      <p className="text-sm text-text-muted">
        Del maestro a la costurera: quién trabaja contigo y en qué oficio. Si tiene perfil en Nariño Cultura, escribe
        su enlace (por ejemplo, rosa-la-costurera) para que su nombre lleve a él.
      </p>
      {value.map((member, index) => (
        <div key={index} className="grid gap-2 sm:grid-cols-[1fr_1fr_1fr_auto]">
          <Input
            aria-label={`Nombre del colaborador ${index + 1}`}
            placeholder="Nombre"
            maxLength={LARGO.nombreColaborador}
            value={member.name}
            onChange={(event) => update(index, 'name', event.target.value)}
          />
          <Input
            aria-label={`Oficio del colaborador ${index + 1}`}
            placeholder="Oficio"
            maxLength={LARGO.oficioColaborador}
            value={member.trade}
            onChange={(event) => update(index, 'trade', event.target.value)}
          />
          <Input
            aria-label={`Enlace del perfil del colaborador ${index + 1}`}
            placeholder="Enlace de su perfil (opcional)"
            maxLength={LARGO.perfilColaborador}
            value={member.artist_slug}
            onChange={(event) => update(index, 'artist_slug', event.target.value)}
          />
          <Button
            type="button"
            variant="outline"
            aria-label={`Quitar al colaborador ${index + 1}`}
            onClick={() => onChange(value.filter((_, i) => i !== index))}
          >
            <Trash2 size={16} />
          </Button>
        </div>
      ))}
      <Button
        type="button"
        variant="outline"
        className="gap-1"
        disabled={value.length >= MEMBERS_MAX}
        onClick={() => onChange([...value, { name: '', trade: '', artist_slug: '' }])}
      >
        <Plus size={16} /> Agregar colaborador
      </Button>
    </fieldset>
  )
}
