import { useState } from 'react'
import { Plus, X } from 'lucide-react'

import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { LARGO } from '@/constants/limites'

export const SERVICES_MAX = 10

/**
 * Oficios y servicios del creador (RF42): se escriben uno a uno y se ven como etiquetas que se pueden quitar.
 * Como el backend, ignora los repetidos sin distinguir mayúsculas y admite hasta 10.
 */
export function ServicesEditor({ value, onChange }: { value: string[]; onChange: (next: string[]) => void }) {
  const [draft, setDraft] = useState('')
  const full = value.length >= SERVICES_MAX

  const add = () => {
    const name = draft.trim()
    if (!name || full) return
    if (!value.some((s) => s.toLowerCase() === name.toLowerCase())) onChange([...value, name])
    setDraft('')
  }

  return (
    <div className="space-y-2 md:col-span-2">
      <Label htmlFor="newService">Oficios y servicios</Label>
      <div className="flex gap-2">
        {/* El campo toma el ancho que deja el botón, y el ejemplo es corto para caber entero en un celular */}
        <Input
          id="newService"
          className="min-w-0 flex-1"
          value={draft}
          maxLength={LARGO.servicio}
          disabled={full}
          placeholder={full ? `Máximo ${SERVICES_MAX}` : 'Ej.: talla en madera'}
          onChange={(event) => setDraft(event.target.value)}
          onKeyDown={(event) => {
            if (event.key === 'Enter') {
              event.preventDefault()
              add()
            }
          }}
        />
        <Button type="button" variant="outline" className="flex-none gap-1" onClick={add} disabled={full || !draft.trim()}>
          <Plus size={16} /> Agregar
        </Button>
      </div>
      {value.length > 0 && (
        <ul className="flex flex-wrap gap-2" aria-label="Oficios y servicios agregados">
          {value.map((service) => (
            <li key={service} className="inline-flex items-center gap-1 rounded-full bg-magenta-tint px-3 py-1 text-sm text-magenta">
              {service}
              <button
                type="button"
                aria-label={`Quitar ${service}`}
                className="rounded-full p-0.5 hover:bg-magenta/10"
                onClick={() => onChange(value.filter((s) => s !== service))}
              >
                <X size={14} />
              </button>
            </li>
          ))}
        </ul>
      )}
    </div>
  )
}
