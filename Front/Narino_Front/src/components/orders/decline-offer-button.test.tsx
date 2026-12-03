import { describe, it, expect, beforeEach, vi } from 'vitest'
import { fireEvent, screen, waitFor, within } from '@testing-library/react'
import { AxiosError, type AxiosResponse } from 'axios'

import { declineAuctionOffer } from '@/api/marketplace.api'
import { DeclineOfferButton } from '@/components/orders/decline-offer-button'
import { TEXTOS_SUBASTA } from '@/constants/textos-subasta'
import { renderWithProviders } from '@/test/render'
import { getButton } from '@/test/queries'

const toast = vi.hoisted(() => ({ success: vi.fn(), error: vi.fn() }))
vi.mock('sonner', () => ({ toast }))
vi.mock('@/api/marketplace.api', () => ({ declineAuctionOffer: vi.fn() }))
const mockedDecline = vi.mocked(declineAuctionOffer)

function abrirYConfirmar() {
  fireEvent.click(getButton('No me interesa'))
  const dialogo = screen.getByRole('alertdialog', { name: '¿Rechazar la oferta?' })
  expect(within(dialogo).getByText('La obra vuelve al catálogo y no se te volverá a ofrecer.')).toBeInTheDocument()
  fireEvent.click(within(dialogo).getByRole('button', { name: 'No me interesa' }))
}

describe('DeclineOfferButton (#508)', () => {
  beforeEach(() => vi.clearAllMocks())

  it('pide confirmación, rechaza la oferta y lo avisa', async () => {
    mockedDecline.mockResolvedValue({ id: 'o1' } as never)
    renderWithProviders(<DeclineOfferButton orderId="o1" disabled={false} />)
    abrirYConfirmar()
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith(TEXTOS_SUBASTA.ofertaRechazada))
    expect(mockedDecline).toHaveBeenCalledWith('o1')
    await waitFor(() => expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument())
  })

  it('si el servidor no deja rechazarla muestra su mensaje', async () => {
    const detail = 'Tienes un pago en curso para esta orden: espera a que Wompi lo resuelva.'
    mockedDecline.mockRejectedValue(
      new AxiosError('x', 'ERR', undefined, undefined, { status: 400, data: { detail } } as AxiosResponse),
    )
    renderWithProviders(<DeclineOfferButton orderId="o1" disabled={false} />)
    abrirYConfirmar()
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith(detail))
  })

  it('cancelar no rechaza nada, y mientras se abre un pago el botón no se puede tocar', () => {
    const { unmount } = renderWithProviders(<DeclineOfferButton orderId="o1" disabled={false} />)
    fireEvent.click(getButton('No me interesa'))
    fireEvent.click(getButton('Cancelar'))
    expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument()
    expect(mockedDecline).not.toHaveBeenCalled()
    unmount()
    renderWithProviders(<DeclineOfferButton orderId="o1" disabled />)
    expect(getButton('No me interesa')).toBeDisabled()
  })
})
