import { afterEach, beforeEach, describe, it, expect, vi } from 'vitest'
import { act, screen, waitFor } from '@testing-library/react'

import PaymentDeclinedPage from '@/pages/payment/PaymentDeclinedPage'
import PaymentPendingPage from '@/pages/payment/PaymentPendingPage'
import PaymentSuccessPage from '@/pages/payment/PaymentSuccessPage'
import { INTERVALO_MS, MAX_CONSULTAS } from '@/pages/payment/PaymentPendingPage'
import { getOrder } from '@/api/marketplace.api'
import { ROUTES } from '@/constants/routes'
import { renderWithProviders } from '@/test/render'
import type { Order, OrderStatus } from '@/types'

vi.mock('@/api/marketplace.api', () => ({ getOrder: vi.fn() }))

const ORDEN = 'a1b2c3d4-0000-0000-0000-000000000000'
const orden = (status: OrderStatus) => ({ id: ORDEN, status }) as Order

function vuelta() {
  return renderWithProviders(<PaymentPendingPage />, {
    route: `/payment/return/${ORDEN}?id=01-1531231271-19365`,
    path: '/payment/return/:orderId',
  })
}

async function pasaUnIntervalo() {
  await act(async () => {
    await vi.advanceTimersByTimeAsync(INTERVALO_MS)
  })
}

describe('Páginas de resultado de pago', () => {
  it('rechazado: ofrece reintentar en el checkout y volver al catálogo', () => {
    renderWithProviders(<PaymentDeclinedPage />)
    expect(screen.getByRole('heading', { name: 'Pago rechazado' })).toBeInTheDocument()
    expect(screen.getByText(/Las obras que siguen disponibles volvieron a tu carrito/)).toBeInTheDocument()
    expect(screen.getByRole('link', { name: 'Intentar de nuevo' })).toHaveAttribute('href', ROUTES.CHECKOUT)
    expect(screen.getByRole('link', { name: 'Volver al catálogo' })).toHaveAttribute('href', ROUTES.ARTWORKS)
  })

  it('rechazado en una subasta (#511): la obra sigue reservada y se reintenta desde los pedidos', () => {
    renderWithProviders(<PaymentDeclinedPage />)
    expect(screen.getByText(/la obra sigue reservada para ti/)).toBeInTheDocument()
    expect(screen.getByRole('link', { name: 'Ver mis pedidos' })).toHaveAttribute('href', ROUTES.ORDERS)
  })

  it('pendiente sin orden: dice que se verifica y enlaza a pedidos e inicio, sin consultar nada', () => {
    renderWithProviders(<PaymentPendingPage />)
    expect(screen.getByRole('heading', { name: 'Pago en proceso' })).toBeInTheDocument()
    expect(screen.getByText(/Tu transacción está siendo verificada/)).toBeInTheDocument()
    expect(screen.getByRole('link', { name: 'Revisar mis pedidos' })).toHaveAttribute('href', ROUTES.ORDERS)
    expect(screen.getByRole('link', { name: 'Volver al inicio' })).toHaveAttribute('href', ROUTES.HOME)
    expect(getOrder).not.toHaveBeenCalled()
  })

  it('exitoso con orden: muestra el número abreviado en mayúsculas', () => {
    renderWithProviders(<PaymentSuccessPage />, { state: { orderId: 'abcdef12-3456' } })
    expect(screen.getByRole('heading', { name: '¡Pago confirmado!' })).toBeInTheDocument()
    expect(screen.getByText('Orden: #ABCDEF12')).toBeInTheDocument()
    expect(screen.getByRole('link', { name: 'Ver mis pedidos' })).toHaveAttribute('href', ROUTES.ORDERS)
    expect(screen.getByRole('link', { name: 'Seguir explorando' })).toHaveAttribute('href', ROUTES.ARTWORKS)
  })

  it('exitoso sin estado: no muestra número de orden', () => {
    renderWithProviders(<PaymentSuccessPage />)
    expect(screen.queryByText(/Orden:/)).not.toBeInTheDocument()
  })
})

describe('Vuelta de Wompi con la orden: espera la confirmación, como la app', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    vi.useFakeTimers({ shouldAdvanceTime: true })
  })
  afterEach(() => vi.useRealTimers())

  it('consulta la orden hasta que se paga y lleva a «¡Pago confirmado!»', async () => {
    vi.mocked(getOrder).mockResolvedValueOnce(orden('PENDIENTE')).mockResolvedValue(orden('PAGADO'))
    vuelta()
    expect(await screen.findByRole('status')).toHaveTextContent('Esperando la confirmación del pago… Esta página se actualiza sola.')
    expect(getOrder).toHaveBeenCalledWith(ORDEN)
    await pasaUnIntervalo()
    expect(screen.getByTestId('location')).toHaveTextContent(ROUTES.PAYMENT_SUCCESS)
  })

  it.each(['CANCELADO', 'REEMBOLSADO'] as const)('si la orden queda %s lleva a «Pago rechazado»', async (estado) => {
    vi.mocked(getOrder).mockResolvedValue(orden(estado))
    vuelta()
    await waitFor(() => expect(screen.getByTestId('location')).toHaveTextContent(ROUTES.PAYMENT_DECLINED))
  })

  it('si una consulta falla, sigue esperando', async () => {
    vi.mocked(getOrder).mockRejectedValueOnce(new Error('sin red')).mockResolvedValue(orden('PAGADO'))
    vuelta()
    expect(await screen.findByRole('status')).toHaveTextContent('Esperando la confirmación del pago…')
    await pasaUnIntervalo()
    expect(screen.getByTestId('location')).toHaveTextContent(ROUTES.PAYMENT_SUCCESS)
  })

  it('si la orden no existe, no la consulta más y dice que se verifica', async () => {
    vi.mocked(getOrder).mockResolvedValue(null)
    vuelta()
    expect(await screen.findByText(/Tu transacción está siendo verificada/)).toBeInTheDocument()
    await pasaUnIntervalo()
    expect(getOrder).toHaveBeenCalledTimes(1)
  })

  it('a los 10 minutos sin confirmación deja de consultar y remite a los pedidos', async () => {
    vi.mocked(getOrder).mockResolvedValue(orden('PENDIENTE'))
    vuelta()
    await screen.findByRole('status')
    for (let i = 1; i < MAX_CONSULTAS; i += 1) await pasaUnIntervalo()
    expect(screen.getByRole('status')).toHaveTextContent('Aún no recibimos la confirmación. Puedes verificar más tarde en tus pedidos.')
    await pasaUnIntervalo()
    expect(getOrder).toHaveBeenCalledTimes(MAX_CONSULTAS)
    expect(screen.getByTestId('location')).toHaveTextContent(`/payment/return/${ORDEN}`)
  })
})
