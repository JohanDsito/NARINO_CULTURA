import { useState } from 'react'
import { ArrowDown, ArrowUp, Pencil, Trash2 } from 'lucide-react'

import type { PortfolioItem } from '@/api/portfolio.api'
import { FormField } from '@/components/forms/form-field'
import { Badge } from '@/components/ui/badge'
import { Button } from '@/components/ui/button'
import { Card } from '@/components/ui/card'
import { Input } from '@/components/ui/input'
import { Textarea } from '@/components/ui/textarea'
import { LARGO } from '@/constants/limites'
import { PORTFOLIO_KIND_LABELS } from '@/constants/labels'

import { PortfolioMedia } from './portfolio-media'

/** Un elemento de «Fotos y videos» en el panel del artista: se edita, se mueve o se borra. */
export function PortfolioItemCard({
  item,
  isFirst,
  isLast,
  busy,
  onSave,
  onMove,
  onDelete,
}: {
  item: PortfolioItem
  isFirst: boolean
  isLast: boolean
  busy: boolean
  onSave: (changes: { title: string; description: string }) => Promise<boolean>
  onMove: (direction: -1 | 1) => void
  onDelete: () => void
}) {
  const [editing, setEditing] = useState(false)
  const [title, setTitle] = useState(item.title)
  const [description, setDescription] = useState(item.description)
  const [titleError, setTitleError] = useState<string>()

  const startEditing = () => {
    setTitle(item.title)
    setDescription(item.description)
    setTitleError(undefined)
    setEditing(true)
  }

  const save = async () => {
    if (!title.trim()) {
      setTitleError('Escribe un título.')
      return
    }
    if (await onSave({ title: title.trim(), description: description.trim() })) setEditing(false)
  }

  return (
    <Card className="overflow-hidden p-0">
      <PortfolioMedia item={item} />
      <div className="space-y-3 p-4">
        {editing ? (
          <>
            <FormField id={`titulo-${item.id}`} label="Título" error={titleError}>
              <Input id={`titulo-${item.id}`} value={title} maxLength={LARGO.tituloPortafolio} onChange={(e) => setTitle(e.target.value)} />
            </FormField>
            <FormField id={`descripcion-${item.id}`} label="Descripción (opcional)">
              <Textarea
                id={`descripcion-${item.id}`}
                value={description}
                maxLength={LARGO.descripcionPortafolio}
                onChange={(e) => setDescription(e.target.value)}
              />
            </FormField>
            <div className="flex gap-2">
              <Button size="sm" onClick={save} disabled={busy}>
                Guardar
              </Button>
              <Button size="sm" variant="outline" onClick={() => setEditing(false)} disabled={busy}>
                Cancelar
              </Button>
            </div>
          </>
        ) : (
          <>
            <div className="flex items-start justify-between gap-2">
              <h3 className="font-display text-[15px] font-bold text-text-primary">{item.title}</h3>
              <Badge variant="secondary">{PORTFOLIO_KIND_LABELS[item.kind]}</Badge>
            </div>
            {item.description && <p className="font-body text-[13px] text-text-muted">{item.description}</p>}
            <div className="flex flex-wrap gap-2">
              <Button
                size="sm"
                variant="outline"
                aria-label={`Subir «${item.title}»`}
                onClick={() => onMove(-1)}
                disabled={busy || isFirst}
              >
                <ArrowUp size={14} aria-hidden />
              </Button>
              <Button
                size="sm"
                variant="outline"
                aria-label={`Bajar «${item.title}»`}
                onClick={() => onMove(1)}
                disabled={busy || isLast}
              >
                <ArrowDown size={14} aria-hidden />
              </Button>
              <Button size="sm" variant="outline" className="gap-1.5" onClick={startEditing} disabled={busy}>
                <Pencil size={14} aria-hidden /> Editar
              </Button>
              <Button size="sm" variant="outline" className="gap-1.5" onClick={onDelete} disabled={busy}>
                <Trash2 size={14} aria-hidden /> Borrar
              </Button>
            </div>
          </>
        )}
      </div>
    </Card>
  )
}
