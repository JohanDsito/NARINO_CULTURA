import { describe, expect, it } from 'vitest'
import { render, screen } from '@testing-library/react'

import { ArtworkDetailSkeleton } from '@/components/layout/skeletons/artwork-detail-skeleton'
import { AuctionRoomSkeleton } from '@/components/layout/skeletons/auction-room-skeleton'
import { EventDetailSkeleton } from '@/components/layout/skeletons/event-detail-skeleton'
import { FormSkeleton } from '@/components/layout/skeletons/form-skeleton'
import { MediaGridSkeleton } from '@/components/layout/skeletons/media-grid-skeleton'
import { OrderDetailSkeleton } from '@/components/layout/skeletons/order-detail-skeleton'
import { ProfileSkeleton } from '@/components/layout/skeletons/profile-skeleton'

const bloques = (el: HTMLElement) => el.querySelectorAll('.motion-safe\\:animate-brillo').length

describe('Esqueletos de página', () => {
  it.each([
    ['obra', ArtworkDetailSkeleton],
    ['evento', EventDetailSkeleton],
    ['subasta', AuctionRoomSkeleton],
    ['perfil', ProfileSkeleton],
    ['pedido', OrderDetailSkeleton],
  ])('el de %s ocupa al menos una pantalla, anuncia la carga y dibuja bloques', (_nombre, Esqueleto) => {
    render(<Esqueleto label="Cargando algo…" />)
    const estado = screen.getByRole('status')
    expect(estado).toHaveTextContent('Cargando algo…')
    expect(estado).toHaveAttribute('aria-live', 'polite')
    // Reserva el alto de la ventana: el pie no sube mientras llegan los datos
    expect(estado).toHaveClass('min-h-screen')
    expect(bloques(estado)).toBeGreaterThan(5)
  })

  it('el formulario dibuja un campo por cada uno pedido (6 por defecto) y acepta su ancho', () => {
    const { unmount } = render(<FormSkeleton label="Cargando obra…" />)
    // Cada campo tiene etiqueta y caja; más el encabezado (2) y el botón
    expect(bloques(screen.getByRole('status'))).toBe(6 * 2 + 3)
    unmount()

    render(<FormSkeleton label="Cargando evento…" campos={8} className="max-w-3xl" />)
    const estado = screen.getByRole('status')
    expect(estado).toHaveTextContent('Cargando evento…')
    expect(bloques(estado)).toBe(8 * 2 + 3)
    expect(estado.firstElementChild?.nextElementSibling).toHaveClass('max-w-3xl')
  })

  it('la cuadrícula del portafolio dibuja seis recuadros 16:9 sin que el texto oculto ocupe una celda', () => {
    render(<MediaGridSkeleton label="Cargando tus fotos y videos…" />)
    const estado = screen.getByRole('status')
    expect(estado).toHaveClass('grid')
    expect(estado.querySelectorAll('.aspect-video')).toHaveLength(6)
    expect(screen.getByText('Cargando tus fotos y videos…')).toHaveClass('sr-only')
  })
})
