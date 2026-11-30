import { useState } from 'react'
import type { FormEvent } from 'react'

import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { Select } from '@/components/ui/select'
import type { Artwork, Auction } from '@/types'
import {
  DURATION_DAYS,
  MAX_BASE_PRICE,
  auctionDuration,
  defaultStart,
  durationLabel,
  exactDurationLabel,
  toLocalInput,
  type AuctionFormValues,
} from '@/utils/auctionSchedule'
import { cn, formatCurrency } from '@/utils'

export interface AuctionFormProps {
  /** Al abrir: las obras DISPONIBLES de la persona. */
  artworks?: Artwork[]
  /** Al editar: la subasta PENDIENTE que se edita (la obra no se cambia). */
  auction?: Auction
  isPending: boolean
  /** Error del servidor que se muestra sobre el botón. */
  serverError?: string | null
  onSubmit: (values: AuctionFormValues, artwork: string) => void
}

/** Duración con la que arranca el formulario al abrir una subasta. */
const DEFAULT_DAYS = 7

/** Formulario para abrir una subasta o editar una que está en revisión. Valida antes de enviar. */
export function AuctionForm({ artworks = [], auction, isPending, serverError, onSubmit }: AuctionFormProps) {
  const editing = Boolean(auction)
  const [artwork, setArtwork] = useState(auction?.artwork ?? '')
  const [price, setPrice] = useState(auction ? String(parseFloat(auction.base_price)) : '')
  const [start, setStart] = useState(auction ? toLocalInput(new Date(auction.starts_at)) : defaultStart())
  const [days, setDays] = useState<number | null>(editing ? null : DEFAULT_DAYS)
  const [error, setError] = useState<string | null>(null)

  const originalStart = auction ? toLocalInput(new Date(auction.starts_at)) : null

  function handleSubmit(e: FormEvent) {
    e.preventDefault()
    const basePrice = Number(price)
    if (!editing && !artwork) return setError('Elige la obra que vas a subastar.')
    if (!price || !Number.isInteger(basePrice) || basePrice <= 0) {
      return setError('El precio base debe ser un número entero mayor que 0.')
    }
    if (basePrice > MAX_BASE_PRICE) return setError(`El precio base no puede pasar de ${formatCurrency(MAX_BASE_PRICE)}.`)
    if (!start) return setError('Elige cuándo empieza la subasta.')
    if (start !== originalStart && new Date(start).getTime() <= Date.now()) {
      return setError('La subasta debe empezar en el futuro.')
    }
    setError(null)
    onSubmit({ basePrice, start, days }, artwork)
  }

  const shownError = error ?? serverError

  return (
    <form onSubmit={handleSubmit} noValidate className="space-y-8">
      <section className="space-y-3">
        <h2 className="font-display font-bold text-text-primary text-[18px]">¿Qué obra vas a subastar?</h2>
        {editing ? (
          <p className="font-body text-sm text-text-primary">
            {auction!.artwork_title ?? 'Obra de la subasta'}
            <span className="block text-text-muted text-[13px]">La obra de una subasta no se puede cambiar.</span>
          </p>
        ) : (
          <div className="space-y-1.5">
            <Label htmlFor="auction-artwork">Obra</Label>
            <Select id="auction-artwork" value={artwork} onChange={(e) => setArtwork(e.target.value)}>
              <option value="">Elige una obra</option>
              {artworks.map((a) => (
                <option key={a.id} value={a.id}>
                  {a.title}
                </option>
              ))}
            </Select>
            <p className="font-body text-[13px] text-text-muted">Solo aparecen tus obras disponibles.</p>
          </div>
        )}
      </section>

      <section className="space-y-1.5">
        <Label htmlFor="auction-price">Precio base</Label>
        <Input
          id="auction-price"
          type="number"
          inputMode="numeric"
          min={1}
          step={1000}
          value={price}
          onChange={(e) => setPrice(e.target.value)}
          placeholder="Ej: 300000"
        />
        <p className="font-body text-[13px] text-text-muted">Las pujas empiezan desde aquí.</p>
      </section>

      <section className="space-y-3">
        <h2 className="font-display font-bold text-text-primary text-[18px]">¿Cuándo y por cuánto tiempo?</h2>
        <div className="space-y-1.5">
          <Label htmlFor="auction-start">Empieza</Label>
          <Input id="auction-start" type="datetime-local" value={start} onChange={(e) => setStart(e.target.value)} />
        </div>
        <fieldset className="space-y-2">
          <legend className="font-body text-sm font-medium text-text-primary mb-2">Duración</legend>
          {auction && days === null && (
            <p className="font-body text-[13px] text-text-muted">
              Duración actual: {exactDurationLabel(auctionDuration(auction))}
            </p>
          )}
          <div className="flex flex-wrap gap-2">
            {DURATION_DAYS.map((d) => (
              <button
                key={d}
                type="button"
                aria-pressed={days === d}
                onClick={() => setDays(d)}
                className={cn(
                  'rounded-full border px-4 py-1.5 font-body text-sm font-semibold transition-colors',
                  days === d
                    ? 'border-oro-fill bg-oro-fill text-on-oro'
                    : 'border-border text-text-primary hover:border-oro',
                )}
              >
                {durationLabel(d)}
              </button>
            ))}
          </div>
        </fieldset>
      </section>

      {!editing && (
        <p className="font-body text-[13px] text-text-muted">
          Un administrador revisa cada subasta antes de publicarla. Te avisaremos cuando salga en vivo.
        </p>
      )}

      {shownError && (
        <p role="alert" className="font-body text-sm text-error">
          {shownError}
        </p>
      )}

      <Button type="submit" variant="primary" disabled={isPending} className="w-full sm:w-auto">
        {editing ? 'Guardar cambios' : 'Enviar a revisión'}
      </Button>
    </form>
  )
}
