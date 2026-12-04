import { beforeEach, describe, expect, it, vi } from 'vitest'
import { fireEvent, screen, waitFor } from '@testing-library/react'
import { toast } from 'sonner'

import { getAddresses, quoteOrder, setOrderDelivery } from '@/api/shipping.api'
import { EntregaDeLaOrden } from '@/components/orders/entrega-de-la-orden'
import { makeShipment } from '@/test/fixtures'
import { renderWithProviders } from '@/test/render'
import type { Order, Quote } from '@/types'

vi.mock('@/api/shipping.api', async (importOriginal) => ({
  ...(await importOriginal<typeof import('@/api/shipping.api')>()),
  getAddresses: vi.fn(),
  quoteOrder: vi.fn(),
  setOrderDelivery: vi.fn(),
}))
vi.mock('sonner', () => ({ toast: { success: vi.fn(), error: vi.fn() } }))

const mockedQuote = vi.mocked(quoteOrder)
const mockedSet = vi.mocked(setOrderDelivery)

const orden = (overrides: Partial<Order> = {}): Order => ({
  id: 'o1',
  buyer: 'u1',
  total_amount: '300000.00',
  status: 'PENDIENTE',
  order_type: 'SUBASTA',
  payment_due_at: null,
  items: [],
  payment: null,
  shipments: [],
  created_at: '',
  ...overrides,
})

const cotizacion: Quote = {
  groups: [
    {
      artist_id: 'ar1',
      artist_name: 'Ana',
      items: [{ artwork_id: 'w1', title: 'Volcán', price: '300000.00' }],
      subtotal: '300000.00',
      dispatch_days: 5,
      options: [
        { method: 'ENVIO', available: true, cost: '15000.00', zone: 'NACIONAL', reason: '' },
        { method: 'RECOGER', available: true, cost: '0.00', zone: '', reason: '' },
      ],
      selected: null,
      shipping_cost: null,
      pilot_test: false,
    },
  ],
  items_total: '300000.00',
  shipping_total: null,
  total: null,
}

const direccion = {
  id: 'd1',
  recipient_name: 'Carmen',
  recipient_phone: '3001234567',
  municipality: '11001',
  place: null,
  address_line: 'Calle 1',
  neighborhood: '',
  instructions: '',
  is_default: true,
  created_at: '',
}

describe('EntregaDeLaOrden (subasta ganada o compra de antes de la 1.15.0)', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    vi.mocked(getAddresses).mockResolvedValue([direccion])
    mockedQuote.mockResolvedValue(cotizacion)
  })

  it('sin entrega se abre sola; elegir y guardar suma el envío y deja pagar', async () => {
    mockedSet.mockResolvedValue(orden({ total_amount: '315000.00', shipments: [makeShipment()] }))
    renderWithProviders(<EntregaDeLaOrden order={orden()} />)
    await waitFor(() => expect(mockedQuote).toHaveBeenCalledWith('o1', { address_id: 'd1' }))
    const guardar = screen.getByRole('button', { name: 'Guardar la entrega' })
    expect(guardar).toBeDisabled()
    fireEvent.click(await screen.findByRole('radio', { name: /Envío por transportadora/ }))
    expect(screen.getByText(/Total con la entrega/).textContent).toMatch(/315\.000/)
    expect(screen.queryByRole('button', { name: 'Cancelar' })).not.toBeInTheDocument()
    fireEvent.click(guardar)
    await waitFor(() =>
      expect(mockedSet).toHaveBeenCalledWith('o1', {
        address_id: 'd1',
        deliveries: [{ artist_id: 'ar1', method: 'ENVIO' }],
        expected_total: '315000.00',
      }),
    )
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Guardamos la entrega. Ya puedes pagar.'))
    expect(screen.getByRole('button', { name: 'Cambiar la entrega' })).toBeInTheDocument()
  })

  it('si es de prueba del piloto no pide dirección', async () => {
    mockedQuote.mockResolvedValue({ ...cotizacion, groups: [{ ...cotizacion.groups[0], pilot_test: true }] })
    renderWithProviders(<EntregaDeLaOrden order={orden()} />)
    expect(await screen.findByRole('radio', { name: /Recoger en persona/ })).toBeInTheDocument()
    expect(screen.queryByLabelText('¿A dónde te la enviamos?')).not.toBeInTheDocument()
  })

  it('con entrega, se cambia solo si la persona lo pide; cancelar la vuelve a cerrar', async () => {
    renderWithProviders(<EntregaDeLaOrden order={orden({ shipments: [makeShipment()] })} />)
    expect(mockedQuote).not.toHaveBeenCalled()
    fireEvent.click(screen.getByRole('button', { name: 'Cambiar la entrega' }))
    fireEvent.click(await screen.findByRole('radio', { name: /Recoger en persona/ }))
    fireEvent.click(screen.getByRole('button', { name: 'Cancelar' }))
    expect(screen.queryByRole('radio')).not.toBeInTheDocument()
  })

  it('al cambiarla aparece marcada la que ya tiene la orden, y se puede guardar sin tocar nada', async () => {
    mockedQuote.mockResolvedValue({ ...cotizacion, groups: [{ ...cotizacion.groups[0], selected: 'RECOGER' }] })
    mockedSet.mockResolvedValue(orden({ shipments: [makeShipment()] }))
    renderWithProviders(<EntregaDeLaOrden order={orden({ shipments: [makeShipment()] })} />)
    fireEvent.click(screen.getByRole('button', { name: 'Cambiar la entrega' }))
    expect(await screen.findByRole('radio', { name: /Recoger en persona/ })).toBeChecked()
    fireEvent.click(screen.getByRole('button', { name: 'Guardar la entrega' }))
    await waitFor(() =>
      expect(mockedSet).toHaveBeenCalledWith('o1', {
        address_id: null,
        deliveries: [{ artist_id: 'ar1', method: 'RECOGER' }],
        expected_total: '300000.00',
      }),
    )
  })

  it('si el total cambió (409) lo dice y vuelve a cotizar; otro error, el mensaje del servidor', async () => {
    renderWithProviders(<EntregaDeLaOrden order={orden()} />)
    fireEvent.click(await screen.findByRole('radio', { name: /Recoger en persona/ }))
    mockedSet.mockRejectedValueOnce({ isAxiosError: true, response: { status: 409, data: { total: '310000.00' } } })
    const cotizadas = mockedQuote.mock.calls.length
    fireEvent.click(screen.getByRole('button', { name: 'Guardar la entrega' }))
    await waitFor(() =>
      expect(toast.error).toHaveBeenCalledWith(expect.stringMatching(/^El total cambió a \$\s?310\.000\. Revísalo y vuelve a guardar\.$/)),
    )
    await waitFor(() => expect(mockedQuote.mock.calls.length).toBeGreaterThan(cotizadas))

    mockedSet.mockRejectedValueOnce(new Error('Ya iniciaste el pago de esta orden.'))
    await waitFor(() => expect(screen.getByRole('button', { name: 'Guardar la entrega' })).toBeEnabled())
    fireEvent.click(screen.getByRole('button', { name: 'Guardar la entrega' }))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('Ya iniciaste el pago de esta orden.'))
    expect(mockedSet.mock.calls[1][1].address_id).toBeNull()
  })

  it('sin direcciones cotiza sin dirección; mientras guarda, el botón lo dice', async () => {
    vi.mocked(getAddresses).mockResolvedValue([])
    mockedSet.mockReturnValue(new Promise(() => {}))
    renderWithProviders(<EntregaDeLaOrden order={orden()} />)
    await waitFor(() => expect(mockedQuote).toHaveBeenCalledWith('o1', { address_id: null }))
    fireEvent.click(await screen.findByRole('radio', { name: /Recoger en persona/ }))
    fireEvent.click(screen.getByRole('button', { name: 'Guardar la entrega' }))
    expect(await screen.findByRole('button', { name: 'Guardando…' })).toBeDisabled()
  })

  it('si la cotización falla, lo dice y deja reintentar', async () => {
    mockedQuote.mockRejectedValueOnce(new Error('El plazo para pagar esta orden venció.'))
    renderWithProviders(<EntregaDeLaOrden order={orden()} />)
    expect(await screen.findByText('El plazo para pagar esta orden venció.')).toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: 'Reintentar' }))
    expect(await screen.findByRole('radio', { name: /Recoger en persona/ })).toBeInTheDocument()
  })
})
