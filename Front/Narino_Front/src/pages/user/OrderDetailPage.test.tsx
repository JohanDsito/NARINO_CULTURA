import { describe, it, expect, beforeEach, vi } from 'vitest'
import { QueryClient, QueryClientProvider } from '@tanstack/react-query'
import { fireEvent, render, screen, within } from '@testing-library/react'
import { MemoryRouter, Route, Routes } from 'react-router-dom'

import { getOrder } from '@/api/marketplace.api'
import OrderDetailPage from '@/pages/user/OrderDetailPage'
import type { Order } from '@/types'
import { getButton, getLink } from '@/test/queries'
import { makeShipment } from '@/test/fixtures'

vi.mock('@/api/marketplace.api', () => ({ getOrder: vi.fn() }))
vi.mock('@/api/shipping.api', () => ({
  getAddresses: vi.fn().mockResolvedValue([]),
  quoteOrder: vi.fn().mockResolvedValue({ groups: [], items_total: '0.00', shipping_total: null, total: null }),
}))
const mutate = vi.fn()
vi.mock('@/hooks/useStartPayment', () => ({
  useStartPayment: () => ({ mutate, isPending: false, variables: undefined }),
}))

const mockedGetOrder = vi.mocked(getOrder)
const ID = 'a1b2c3d4-0000-0000-0000-000000000000'

function order(overrides: Partial<Order> = {}): Order {
  return {
    id: ID,
    buyer: 'u1',
    total_amount: '410000.00',
    status: 'PAGADO',
    order_type: 'COMPRA_DIRECTA',
    payment_due_at: null,
    items: [
      {
        id: 'i1',
        artwork: 'w1',
        artwork_title: 'Volcán Galeras',
        artwork_image_url: 'https://img.test/galeras.jpg',
        artist_name: 'Ana Barniz',
        artist_slug: 'ana-barniz',
        price: '410000.00',
      },
    ],
    payment: {
      transaction_id: 't1',
      status: 'APROBADO',
      payment_method: 'PSE',
      receipt_url: 'https://comprobantes.wompi.test/r/1',
      updated_at: '',
    },
    shipments: [makeShipment()],
    created_at: '2026-11-21T10:00:00-05:00',
    ...overrides,
  }
}

function renderPage(id = ID) {
  const queryClient = new QueryClient({ defaultOptions: { queries: { retry: false } } })
  return render(
    <QueryClientProvider client={queryClient}>
      <MemoryRouter initialEntries={[`/orders/${id}`]}>
        <Routes>
          <Route path="/orders/:id" element={<OrderDetailPage />} />
        </Routes>
      </MemoryRouter>
    </QueryClientProvider>,
  )
}

describe('OrderDetailPage', () => {
  beforeEach(() => {
    vi.clearAllMocks()
  })

  it('mientras carga muestra el cargador y pide la orden de la URL', () => {
    mockedGetOrder.mockReturnValue(new Promise(() => {}))
    renderPage()
    expect(screen.getByText('Cargando pedido…')).toBeInTheDocument()
    expect(mockedGetOrder).toHaveBeenCalledWith(ID)
  })

  it('muestra el código, la fecha, el estado, las obras con sus enlaces, el total y el pago', async () => {
    mockedGetOrder.mockResolvedValue(order())
    renderPage()
    expect(await screen.findByRole('heading', { level: 1, name: 'Orden #A1B2C3D4' })).toBeInTheDocument()
    expect(screen.getByText('Creada el 21 de noviembre 2026')).toBeInTheDocument()
    expect(screen.getByText('Pagado')).toBeInTheDocument()
    expect(screen.getByText('Compra directa')).toBeInTheDocument()

    const obras = screen.getByRole('region', { name: 'Obras en esta orden' })
    expect(within(obras).getByRole('link', { name: 'Volcán Galeras' })).toHaveAttribute('href', '/artworks/w1')
    expect(within(obras).getByRole('link', { name: 'Ana Barniz' })).toHaveAttribute('href', '/artists/ana-barniz')
    expect(within(obras).getByRole('img', { name: 'Volcán Galeras' })).toHaveAttribute('src', 'https://img.test/galeras.jpg')
    expect(within(obras).getByText('Total')).toBeInTheDocument()
    expect(within(obras).getAllByText('$410.000')).toHaveLength(2)

    expect(screen.getByText('Pagado con PSE')).toBeInTheDocument()
    expect(getLink('Ver comprobante')).toHaveAttribute('href', 'https://comprobantes.wompi.test/r/1')
    expect(getLink(/Volver a mis pedidos/)).toHaveAttribute('href', '/orders')
  })

  it('una obra eliminada conserva título y artista, sin enlaces ni imagen', async () => {
    mockedGetOrder.mockResolvedValue(
      order({
        items: [
          { id: 'i1', artwork: null, artwork_title: 'Obra retirada', artwork_image_url: '', artist_name: 'Ana Barniz', artist_slug: '', price: '100000.00' },
          { id: 'i2', artwork: null, price: '50000.00' },
        ],
      }),
    )
    renderPage()
    const obras = await screen.findByRole('region', { name: 'Obras en esta orden' })
    expect(within(obras).getByText('Obra retirada')).not.toHaveAttribute('href')
    expect(within(obras).getByText('Ana Barniz')).not.toHaveAttribute('href')
    // Sin título guardado se llama "Obra"; sin artista no se muestra nada
    expect(within(obras).getByText('Obra')).toBeInTheDocument()
    expect(within(obras).queryAllByRole('link')).toHaveLength(0)
    expect(within(obras).queryAllByRole('img')).toHaveLength(0)
  })

  it('una orden pendiente ofrece pagarla', async () => {
    mockedGetOrder.mockResolvedValue(order({ status: 'PENDIENTE', payment: null }))
    renderPage()
    fireEvent.click(await screen.findByRole('button', { name: /Pagar ahora/ }))
    expect(mutate).toHaveBeenCalledWith(ID)
    expect(screen.queryByText('Ver comprobante')).not.toBeInTheDocument()
  })

  it('la entrega de la orden: cada envío con su estado; una pagada no se puede cambiar', async () => {
    mockedGetOrder.mockResolvedValue(order({ shipments: [makeShipment({ status: 'ENVIADO' })] }))
    renderPage()
    const entrega = await screen.findByRole('region', { name: 'Entrega' })
    expect(within(entrega).getByText('Enviado')).toBeInTheDocument()
    expect(screen.queryByRole('button', { name: 'Cambiar la entrega' })).not.toBeInTheDocument()
  })

  it('una compra de prueba del piloto solo dice que no se entrega nada (V-0037, I)', async () => {
    const envio = makeShipment({
      method: 'RECOGER',
      cost: '0.00',
      pickup_address: 'Punto de prueba del piloto (no es una dirección real)',
      pickup_code: 'K7M2QX',
      dispatch_due_date: '2026-12-07',
    })
    mockedGetOrder.mockResolvedValue(order({ is_pilot_test: true, shipments: [envio] }))
    renderPage()
    const entrega = await screen.findByRole('region', { name: 'Entrega' })
    expect(within(entrega).getByText('Obra de prueba del piloto: no se entrega nada.')).toBeInTheDocument()
    expect(within(entrega).getByText(envio.artist_name)).toBeInTheDocument()
    for (const texto of [/Punto de prueba/, /K7M2QX/, /a más tardar/, /Por despachar/, /Código de entrega/]) {
      expect(within(entrega).queryByText(texto)).not.toBeInTheDocument()
    }
    expect(within(entrega).queryByRole('button')).not.toBeInTheDocument()
  })

  it('una subasta ganada sin entrega la pide antes de pagar (V-0037)', async () => {
    mockedGetOrder.mockResolvedValue(order({ status: 'PENDIENTE', order_type: 'SUBASTA', payment: null, shipments: [] }))
    renderPage()
    expect(await screen.findByRole('heading', { name: 'Elige cómo recibir tu obra' })).toBeInTheDocument()
    expect(screen.getByText('Elige cómo recibir tu obra antes de pagar.')).toBeInTheDocument()
    expect(screen.queryByRole('button', { name: /Pagar ahora/ })).not.toBeInTheDocument()
    expect(screen.queryByRole('region', { name: 'Entrega' })).not.toBeInTheDocument()
  })

  it('una subasta con entrega deja cambiarla; con el plazo vencido, ya no', async () => {
    mockedGetOrder.mockResolvedValue(order({ status: 'PENDIENTE', order_type: 'SUBASTA', payment: null }))
    const { unmount } = renderPage()
    expect(await screen.findByRole('button', { name: 'Cambiar la entrega' })).toBeInTheDocument()
    unmount()
    mockedGetOrder.mockResolvedValue(
      order({ status: 'PENDIENTE', order_type: 'SUBASTA', payment: null, payment_due_at: '2020-01-01T00:00:00Z' }),
    )
    renderPage()
    expect(await screen.findByText('El plazo para pagar venció.')).toBeInTheDocument()
    expect(screen.queryByRole('button', { name: 'Cambiar la entrega' })).not.toBeInTheDocument()
  })

  it('si la orden no existe o no es de la persona, lo dice y ofrece volver', async () => {
    mockedGetOrder.mockResolvedValue(null)
    renderPage('otra')
    expect(await screen.findByText('Esta orden no existe o no es tuya.')).toBeInTheDocument()
    expect(getLink(/Volver a mis pedidos/)).toHaveAttribute('href', '/orders')
    expect(screen.queryByText('Reintentar')).not.toBeInTheDocument()
  })

  it('si no carga, avisa y "Reintentar" vuelve a pedirla', async () => {
    mockedGetOrder.mockRejectedValueOnce(new Error('red')).mockResolvedValueOnce(order())
    renderPage()
    expect(await screen.findByText('No pudimos cargar la orden.')).toBeInTheDocument()
    fireEvent.click(getButton('Reintentar'))
    expect(await screen.findByRole('heading', { level: 1, name: 'Orden #A1B2C3D4' })).toBeInTheDocument()
    expect(mockedGetOrder).toHaveBeenCalledTimes(2)
  })
})
