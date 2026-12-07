import { describe, it, expect, beforeEach, vi } from 'vitest'
import { QueryClient, QueryClientProvider } from '@tanstack/react-query'
import { fireEvent, render, screen } from '@testing-library/react'
import { MemoryRouter } from 'react-router-dom'

import { getOrders } from '@/api/marketplace.api'
import OrdersPage from '@/pages/user/OrdersPage'
import type { Order } from '@/types'
import { getButton, getLink } from '@/test/queries'
import { makeShipment } from '@/test/fixtures'

vi.mock('@/api/marketplace.api', () => ({ getOrders: vi.fn(), declineAuctionOffer: vi.fn() }))
vi.mock('@/hooks/useStartPayment', () => ({
  useStartPayment: () => ({ mutate: vi.fn(), isPending: false, variables: undefined }),
}))

const mockedGetOrders = vi.mocked(getOrders)
const HOUR = 3600 * 1000

function order(overrides: Partial<Order>): Order {
  return {
    id: 'a1b2c3d4-0000-0000-0000-000000000000',
    buyer: 'u1',
    total_amount: '150000.00',
    status: 'PENDIENTE',
    order_type: 'COMPRA_DIRECTA',
    payment_due_at: null,
    items: [{ id: 'i1', artwork: 'w1', artwork_title: 'Volcán Galeras', price: '150000.00' }],
    payment: null,
    shipments: [makeShipment()],
    created_at: '2026-11-21T10:00:00-05:00',
    ...overrides,
  }
}

function renderPage() {
  const queryClient = new QueryClient({ defaultOptions: { queries: { retry: false } } })
  return render(
    <QueryClientProvider client={queryClient}>
      <MemoryRouter>
        <OrdersPage />
      </MemoryRouter>
    </QueryClientProvider>,
  )
}

describe('OrdersPage', () => {
  beforeEach(() => vi.clearAllMocks())

  describe('filtros por estado y fechas (HU-24)', () => {
    const filtrosVacios = { status: '', date_from: '', date_to: '' }

    it('cada filtro vuelve a pedir los pedidos al backend y «Quitar filtros» los limpia', async () => {
      mockedGetOrders.mockResolvedValue([order({})])
      renderPage()
      expect(await screen.findByText('Volcán Galeras')).toBeInTheDocument()
      expect(mockedGetOrders).toHaveBeenLastCalledWith(filtrosVacios)
      expect(screen.queryByText('Quitar filtros')).not.toBeInTheDocument()

      fireEvent.change(screen.getByLabelText('Estado'), { target: { value: 'PAGADO' } })
      fireEvent.change(screen.getByLabelText('Desde'), { target: { value: '2026-11-01' } })
      fireEvent.change(screen.getByLabelText('Hasta'), { target: { value: '2026-11-30' } })
      await vi.waitFor(() =>
        expect(mockedGetOrders).toHaveBeenLastCalledWith({ status: 'PAGADO', date_from: '2026-11-01', date_to: '2026-11-30' }),
      )
      expect(screen.getByLabelText('Hasta')).toHaveAttribute('min', '2026-11-01')

      fireEvent.click(getButton('Quitar filtros'))
      expect(screen.getByLabelText('Estado')).toHaveValue('')
      expect(screen.getByLabelText('Desde')).toHaveValue('')
    })

    it('con fechas al revés avisa y no consulta', async () => {
      mockedGetOrders.mockResolvedValue([order({})])
      renderPage()
      await screen.findByText('Volcán Galeras')
      fireEvent.change(screen.getByLabelText('Desde'), { target: { value: '2026-11-20' } })
      await vi.waitFor(() => expect(mockedGetOrders).toHaveBeenCalledTimes(2))
      fireEvent.change(screen.getByLabelText('Hasta'), { target: { value: '2026-11-10' } })
      expect(await screen.findByRole('alert')).toHaveTextContent('La fecha final no puede ser anterior a la inicial.')
      expect(screen.getByLabelText('Hasta')).toHaveAttribute('aria-invalid', 'true')
      expect(screen.getByLabelText('Hasta')).toHaveAttribute('aria-describedby', 'pedidos-fechas-error')
      expect(mockedGetOrders).toHaveBeenCalledTimes(2)
    })

    it('si ningún pedido cumple los filtros lo dice, distinto de no haber comprado', async () => {
      mockedGetOrders.mockResolvedValueOnce([order({})]).mockResolvedValue([])
      renderPage()
      await screen.findByText('Volcán Galeras')
      fireEvent.change(screen.getByLabelText('Estado'), { target: { value: 'REEMBOLSADO' } })
      expect(await screen.findByText('Ningún pedido coincide con los filtros.')).toBeInTheDocument()
      // Los filtros siguen a la vista para cambiarlos
      expect(screen.getByLabelText('Estado')).toHaveValue('REEMBOLSADO')
    })

    it('sin pedidos y sin filtros no muestra la barra de filtros', async () => {
      mockedGetOrders.mockResolvedValue([])
      renderPage()
      expect(await screen.findByText('Aún no has realizado ningún pedido.')).toBeInTheDocument()
      expect(screen.queryByLabelText('Estado')).not.toBeInTheDocument()
    })
  })

  it('una orden cuya obra fue eliminada sigue mostrando el título y el precio de la copia', async () => {
    mockedGetOrders.mockResolvedValue([
      order({
        status: 'PAGADO',
        items: [{ id: 'i9', artwork: null, artwork_title: 'Obra que ya no existe', artist_name: 'Ana', price: '150000.00' }],
      }),
    ])
    renderPage()
    expect(await screen.findByText('Obra que ya no existe')).toBeInTheDocument()
    expect(screen.getByText('1 obra')).toBeInTheDocument()
  })
  it('una compra pendiente muestra hasta cuándo se puede pagar', async () => {
    mockedGetOrders.mockResolvedValue([
      order({ payment_due_at: new Date(Date.now() + HOUR).toISOString() }),
    ])
    renderPage()
    expect(await screen.findByText(/paga antes del .* o las obras volverán al catálogo/i)).toBeInTheDocument()
    expect(getButton(/pagar ahora/i)).toBeInTheDocument()
  })

  it('con el plazo vencido no deja pagar y explica qué pasó', async () => {
    mockedGetOrders.mockResolvedValue([
      order({ payment_due_at: new Date(Date.now() - HOUR).toISOString() }),
    ])
    renderPage()
    expect(await screen.findByText(/el plazo para pagar venció/i)).toBeInTheDocument()
    expect(screen.queryByRole('button', { name: /pagar ahora/i })).not.toBeInTheDocument()
  })

  it('una subasta pendiente dice hasta cuándo pagar, sin prometer que la obra vuelve al catálogo (#508)', async () => {
    mockedGetOrders.mockResolvedValue([
      order({ order_type: 'SUBASTA', payment_due_at: new Date(Date.now() + HOUR).toISOString() }),
    ])
    renderPage()
    expect(await screen.findByText(/^paga antes del .*\.$/i)).toBeInTheDocument()
    expect(screen.queryByText(/volverán al catálogo/i)).not.toBeInTheDocument()
    expect(screen.queryByText('Oferta por tu puja')).not.toBeInTheDocument()
    expect(screen.queryByRole('button', { name: 'No me interesa' })).not.toBeInTheDocument()
  })

  it('una subasta vencida solo dice que el plazo venció (#508)', async () => {
    mockedGetOrders.mockResolvedValue([
      order({ order_type: 'SUBASTA', payment_due_at: new Date(Date.now() - HOUR).toISOString() }),
    ])
    renderPage()
    expect(await screen.findByText('El plazo para pagar venció.')).toBeInTheDocument()
  })

  it('la oferta al segundo postor se marca y trae «No me interesa» junto a «Pagar ahora» (#508)', async () => {
    mockedGetOrders.mockResolvedValue([
      order({ order_type: 'SUBASTA', is_second_offer: true, payment_due_at: new Date(Date.now() + HOUR).toISOString() }),
      order({ id: 'b2', order_type: 'SUBASTA', is_second_offer: true, status: 'CANCELADO' }),
    ])
    renderPage()
    expect(await screen.findByText('Oferta por tu puja')).toBeInTheDocument()
    // Solo la pendiente: la que ya se rechazó no lleva marca ni botón
    expect(screen.getAllByText('Oferta por tu puja')).toHaveLength(1)
    expect(getButton('No me interesa')).toBeEnabled()
    expect(getButton(/pagar ahora/i)).toBeInTheDocument()
  })

  it('una compra pagada muestra el medio de pago y el comprobante de Wompi', async () => {
    mockedGetOrders.mockResolvedValue([
      order({
        status: 'PAGADO',
        payment: {
          transaction_id: 't1',
          status: 'APROBADO',
          payment_method: 'CARD',
          receipt_url: 'https://comprobantes.wompi.test/r/1',
          updated_at: '2026-11-21T10:05:00-05:00',
        },
      }),
    ])
    renderPage()
    expect(await screen.findByText('Pagado con tarjeta')).toBeInTheDocument()
    const link = getLink(/ver comprobante/i)
    expect(link).toHaveAttribute('href', 'https://comprobantes.wompi.test/r/1')
    expect(link).toHaveAttribute('target', '_blank')
    expect(link).toHaveAttribute('rel', 'noopener noreferrer')
  })

  it('una orden sin entrega elegida no deja pagar: lleva al detalle a elegirla (V-0037)', async () => {
    mockedGetOrders.mockResolvedValue([order({ order_type: 'SUBASTA', shipments: [] })])
    renderPage()
    expect(await screen.findByRole('link', { name: /Elige cómo recibir tu obra/ })).toHaveAttribute(
      'href',
      '/orders/a1b2c3d4-0000-0000-0000-000000000000',
    )
    expect(screen.queryByRole('button', { name: /Pagar ahora/ })).not.toBeInTheDocument()
  })

  it('cada orden enlaza a su detalle', async () => {
    mockedGetOrders.mockResolvedValue([order({})])
    renderPage()
    expect(await screen.findByText('Volcán Galeras')).toBeInTheDocument()
    expect(getLink('Ver detalle')).toHaveAttribute('href', '/orders/a1b2c3d4-0000-0000-0000-000000000000')
  })

  it('sin comprobante todavía no muestra el enlace', async () => {
    mockedGetOrders.mockResolvedValue([
      order({
        status: 'PAGADO',
        payment: { transaction_id: 't1', status: 'APROBADO', payment_method: 'PSE', receipt_url: '', updated_at: '' },
      }),
    ])
    renderPage()
    expect(await screen.findByText('Pagado con PSE')).toBeInTheDocument()
    expect(screen.queryByRole('link', { name: /ver comprobante/i })).not.toBeInTheDocument()
  })

  it('un comprobante que no es http(s) no se ofrece como enlace', async () => {
    mockedGetOrders.mockResolvedValue([
      order({
        status: 'PAGADO',
        payment: { transaction_id: 't1', status: 'APROBADO', payment_method: 'PSE', receipt_url: 'javascript:alert(1)', updated_at: '' },
      }),
    ])
    renderPage()
    expect(await screen.findByText('Pagado con PSE')).toBeInTheDocument()
    expect(screen.queryByRole('link', { name: /ver comprobante/i })).not.toBeInTheDocument()
  })
})
