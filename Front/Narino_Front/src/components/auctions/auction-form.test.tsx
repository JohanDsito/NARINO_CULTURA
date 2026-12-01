import { describe, expect, it, vi } from 'vitest'
import { fireEvent, render, screen } from '@testing-library/react'

import { AuctionForm } from '@/components/auctions/auction-form'
import type { Artwork, Auction } from '@/types'
import { toLocalInput } from '@/utils/auctionSchedule'

const ARTWORKS = [{ id: 'o1', title: 'Volcán Galeras' } as Artwork]

function pastPending(): Auction {
  // Una subasta en revisión cuyo inicio ya pasó (el admin no la aprobó a tiempo)
  const startsAt = new Date(2020, 0, 1, 9, 0)
  return {
    id: 'a1',
    artwork: 'o1',
    seller: 'u1',
    base_price: '300000.00',
    current_price: '300000.00',
    highest_bidder: null,
    status: 'PENDIENTE',
    starts_at: startsAt.toISOString(),
    ends_at: new Date(startsAt.getTime() + 3 * 86_400_000).toISOString(),
    winner: null,
    created_at: '',
    updated_at: '',
  }
}

function fill({ artwork = 'o1', price = '300000', start }: { artwork?: string; price?: string; start?: string }) {
  fireEvent.change(screen.getByLabelText('Obra'), { target: { value: artwork } })
  fireEvent.change(screen.getByLabelText('Precio base'), { target: { value: price } })
  if (start !== undefined) fireEvent.change(screen.getByLabelText('Empieza'), { target: { value: start } })
  fireEvent.click(screen.getByText('Enviar a revisión'))
}

describe('AuctionForm: validaciones antes de enviar', () => {
  it.each([
    [{ artwork: '' }, 'Elige la obra que vas a subastar.'],
    [{ price: '' }, 'El precio base debe ser un número entero mayor que 0.'],
    [{ price: '0' }, 'El precio base debe ser un número entero mayor que 0.'],
    [{ price: '1500.5' }, 'El precio base debe ser un número entero mayor que 0.'],
    [{ price: '10000000000' }, 'El precio base no puede pasar de $9.999.999.999.'],
    [{ start: '' }, 'Elige cuándo empieza la subasta.'],
    [{ start: '2020-01-01T10:00' }, 'La subasta debe empezar en el futuro.'],
  ])('%o → %s', (values, message) => {
    const onSubmit = vi.fn()
    render(<AuctionForm artworks={ARTWORKS} isPending={false} onSubmit={onSubmit} />)
    fill(values)
    expect(screen.getByRole('alert')).toHaveTextContent(message)
    expect(onSubmit).not.toHaveBeenCalled()
  })

  it('con todo bien envía los valores y la obra, y borra el error anterior', () => {
    const onSubmit = vi.fn()
    render(<AuctionForm artworks={ARTWORKS} isPending={false} onSubmit={onSubmit} />)
    fill({ price: '0' })
    expect(screen.getByRole('alert')).toBeInTheDocument()
    fill({ price: '300000', start: '2031-01-01T10:00' })
    expect(screen.queryByRole('alert')).not.toBeInTheDocument()
    expect(onSubmit).toHaveBeenCalledWith({ basePrice: 300000, start: '2031-01-01T10:00', days: 7 }, 'o1')
  })

  it('el máximo exacto que guarda el backend sí se envía', () => {
    const onSubmit = vi.fn()
    render(<AuctionForm artworks={ARTWORKS} isPending={false} onSubmit={onSubmit} />)
    fill({ price: '9999999999', start: '2031-01-01T10:00' })
    expect(screen.queryByRole('alert')).not.toBeInTheDocument()
    expect(onSubmit).toHaveBeenCalledOnce()
    expect(onSubmit.mock.calls[0][0]).toMatchObject({ basePrice: 9_999_999_999 })
    expect(screen.getByLabelText('Precio base')).toHaveAttribute('max', '9999999999')
  })

  it('el error local tapa el del servidor hasta que se corrige', () => {
    const { rerender } = render(
      <AuctionForm artworks={ARTWORKS} isPending={false} serverError="Error del servidor" onSubmit={vi.fn()} />,
    )
    expect(screen.getByRole('alert')).toHaveTextContent('Error del servidor')
    fill({ price: '0' })
    expect(screen.getByRole('alert')).toHaveTextContent('El precio base debe ser un número entero mayor que 0.')
    rerender(<AuctionForm artworks={ARTWORKS} isPending serverError={null} onSubmit={vi.fn()} />)
    expect(screen.getByText('Enviar a revisión')).toBeDisabled()
  })

  it('al editar, un inicio que ya pasó y no se tocó se puede guardar (solo se cambia el precio)', () => {
    const onSubmit = vi.fn()
    const auction = pastPending()
    render(<AuctionForm auction={auction} isPending={false} onSubmit={onSubmit} />)
    expect(screen.getByText('Obra de la subasta')).toBeInTheDocument()
    expect(screen.getByText('Duración actual: 3 días')).toBeInTheDocument()
    fireEvent.change(screen.getByLabelText('Precio base'), { target: { value: '320000' } })
    fireEvent.click(screen.getByText('Guardar cambios'))
    expect(onSubmit).toHaveBeenCalledWith(
      { basePrice: 320000, start: toLocalInput(new Date(auction.starts_at)), days: null },
      'o1',
    )
  })
})
