import { beforeEach, describe, expect, it, vi } from 'vitest'
import { fireEvent, screen, waitFor, within } from '@testing-library/react'
import { toast } from 'sonner'

import { checkout, getServerCart } from '@/api/marketplace.api'
import { createAddress, getAddresses, getDivipola, quoteCart } from '@/api/shipping.api'
import CheckoutPage from '@/pages/checkout/CheckoutPage'
import { renderWithProviders } from '@/test/render'
import type { Address, Quote, QuoteGroup } from '@/types'

const startPayment = vi.hoisted(() => ({ mutate: vi.fn(), isPending: false }))

vi.mock('@/api/marketplace.api', () => ({ getServerCart: vi.fn(), removeCartItem: vi.fn(), checkout: vi.fn() }))
vi.mock('@/api/shipping.api', async (importOriginal) => ({
  ...(await importOriginal<typeof import('@/api/shipping.api')>()),
  getAddresses: vi.fn(),
  createAddress: vi.fn(),
  quoteCart: vi.fn(),
  getDivipola: vi.fn(),
}))
vi.mock('@/hooks/useStartPayment', () => ({ useStartPayment: () => startPayment }))
vi.mock('sonner', () => ({ toast: { success: vi.fn(), error: vi.fn() } }))

const mockedAddresses = vi.mocked(getAddresses)
const mockedQuote = vi.mocked(quoteCart)
const mockedCheckout = vi.mocked(checkout)

const direccion = (overrides: Partial<Address> = {}): Address => ({
  id: 'd1',
  recipient_name: 'Carmen',
  recipient_phone: '3001234567',
  municipality: '52001',
  place: { code: '52001', name: 'Pasto', department_code: '52', department_name: 'Nariño' },
  address_line: 'Calle 18 # 25-30',
  neighborhood: '',
  instructions: '',
  is_default: false,
  created_at: '',
  ...overrides,
})

const grupo = (overrides: Partial<QuoteGroup> = {}): QuoteGroup => ({
  artist_id: 'ar1',
  artist_name: 'Ana',
  items: [{ artwork_id: 'w1', title: 'Volcán', price: '100000.00' }],
  subtotal: '100000.00',
  dispatch_days: 5,
  options: [
    { method: 'ENVIO', available: true, cost: '12000.00', zone: 'DEPARTAMENTO', reason: '' },
    { method: 'RECOGER', available: true, cost: '0.00', zone: '', reason: '' },
  ],
  selected: null,
  shipping_cost: null,
  pilot_test: false,
  ...overrides,
})

const cotizacion = (groups: QuoteGroup[], items_total = '100000.00'): Quote => ({
  groups,
  items_total,
  shipping_total: null,
  total: null,
})

const axios409 = (total: string) => ({ isAxiosError: true, response: { status: 409, data: { detail: 'El total cambió', total } } })

async function pagarHabilitado() {
  const pagar = await screen.findByRole('button', { name: /Pagar con Wompi/ })
  await waitFor(() => expect(pagar).toBeEnabled())
  return pagar
}

describe('CheckoutPage: la entrega de cada artista (V-0037)', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    vi.mocked(getServerCart).mockResolvedValue({
      id: 'c',
      user: 'u',
      items: [{ id: 'c1', artwork: 'w1', artwork_title: 'Volcán', artwork_price: '100000.00', created_at: '' }],
      created_at: '',
      updated_at: '',
    } as never)
    mockedAddresses.mockResolvedValue([direccion(), direccion({ id: 'd2', recipient_name: 'Luis', is_default: true })])
    mockedQuote.mockResolvedValue(cotizacion([grupo()]))
  })

  it('cotiza con la dirección principal y no deja pagar hasta elegir; con envío suma la tarifa', async () => {
    renderWithProviders(<CheckoutPage />)
    await waitFor(() => expect(mockedQuote).toHaveBeenCalledWith({ address_id: 'd2' }))
    expect(screen.getByLabelText('¿A dónde te la enviamos?')).toHaveValue('d2')
    expect(await screen.findByText('Elige cómo recibir las obras de cada artista.')).toBeInTheDocument()
    expect(screen.getByRole('button', { name: /Pagar con Wompi/ })).toBeDisabled()
    expect(screen.getByText(/Volcán · despacha en hasta 5 días hábiles después del pago/)).toBeInTheDocument()
    expect(screen.getByText('Resto del departamento')).toBeInTheDocument()

    fireEvent.click(screen.getByRole('radio', { name: /Envío por transportadora/ }))
    const resumen = screen.getByText('Resumen').parentElement!
    expect(within(resumen).getByText('Envío').nextSibling).toHaveTextContent(/^\$\s?12\.000$/)
    expect(within(resumen).getByText(/112\.000/)).toBeInTheDocument()
    mockedCheckout.mockResolvedValue({ order_id: 'abcdef12-3456', total_amount: '112000.00' })
    fireEvent.click(await pagarHabilitado())
    await waitFor(() =>
      expect(mockedCheckout).toHaveBeenCalledWith({
        address_id: 'd2',
        deliveries: [{ artist_id: 'ar1', method: 'ENVIO' }],
        expected_total: '112000.00',
      }),
    )
    expect(startPayment.mutate).toHaveBeenCalledWith('abcdef12-3456')
  })

  it('recoger en persona es gratis y no manda dirección; cambiar de dirección vuelve a cotizar', async () => {
    renderWithProviders(<CheckoutPage />)
    fireEvent.click(await screen.findByRole('radio', { name: /Recoger en persona/ }))
    expect(screen.getByText('Te decimos dónde y cuándo apenas pagues.')).toBeInTheDocument()
    const resumen = screen.getByText('Resumen').parentElement!
    expect(within(resumen).getByText('Gratis')).toBeInTheDocument()

    fireEvent.change(screen.getByLabelText('¿A dónde te la enviamos?'), { target: { value: 'd1' } })
    await waitFor(() => expect(mockedQuote).toHaveBeenCalledWith({ address_id: 'd1' }))
    mockedCheckout.mockResolvedValue({ order_id: 'o1', total_amount: '100000.00' })
    fireEvent.click(await pagarHabilitado())
    await waitFor(() =>
      expect(mockedCheckout).toHaveBeenCalledWith({
        address_id: null,
        deliveries: [{ artist_id: 'ar1', method: 'RECOGER' }],
        expected_total: '100000.00',
      }),
    )
  })

  it('si todo es de prueba del piloto no pide dirección: se recoge en el punto de prueba', async () => {
    mockedQuote.mockResolvedValue(
      cotizacion([
        grupo({
          dispatch_days: 1,
          pilot_test: true,
          options: [
            { method: 'ENVIO', available: false, cost: null, zone: '', reason: 'Las obras de prueba del piloto se recogen en persona.' },
            { method: 'RECOGER', available: true, cost: '0.00', zone: '', reason: '' },
          ],
        }),
      ]),
    )
    renderWithProviders(<CheckoutPage />)
    expect(await screen.findByText('Las obras de prueba del piloto se recogen en persona.')).toBeInTheDocument()
    expect(screen.queryByLabelText('¿A dónde te la enviamos?')).not.toBeInTheDocument()
    // Ni plazo ni dónde recogerla: la obra de prueba no se entrega
    expect(screen.getByText('Obra de prueba del piloto: no se entrega nada.')).toBeInTheDocument()
    expect(screen.queryByText(/despacha en hasta/)).not.toBeInTheDocument()
    expect(screen.queryByText('Te decimos dónde y cuándo apenas pagues.')).not.toBeInTheDocument()
    mockedCheckout.mockResolvedValue({ order_id: 'o1', total_amount: '100000.00' })
    fireEvent.click(await pagarHabilitado())
    await waitFor(() =>
      expect(mockedCheckout).toHaveBeenCalledWith({
        address_id: null,
        deliveries: [{ artist_id: 'ar1', method: 'RECOGER' }],
        expected_total: '100000.00',
      }),
    )
  })

  it('una forma no disponible muestra por qué y no se puede elegir; un día hábil va en singular', async () => {
    mockedQuote.mockResolvedValue(
      cotizacion([
        grupo({
          dispatch_days: 1,
          options: [
            { method: 'ENVIO', available: false, cost: null, zone: 'NACIONAL', reason: 'Este artista no envía al resto de Colombia.' },
            { method: 'RECOGER', available: false, cost: null, zone: '', reason: 'Este artista no ofrece recoger en persona.' },
          ],
        }),
        grupo({ artist_id: 'ar2', artist_name: 'Luis', dispatch_days: null, options: [] }),
      ]),
    )
    renderWithProviders(<CheckoutPage />)
    expect(await screen.findByText('Este artista no envía al resto de Colombia.')).toBeInTheDocument()
    expect(screen.getByText('Este artista no ofrece recoger en persona.')).toBeInTheDocument()
    expect(screen.getByRole('radio', { name: /Envío por transportadora/ })).toBeDisabled()
    expect(screen.getByText(/despacha en hasta 1 día hábil después/)).toBeInTheDocument()
    expect(screen.getByRole('button', { name: /Pagar con Wompi/ })).toBeDisabled()
  })

  it('si el total cambió (409), lo dice y vuelve a cotizar', async () => {
    renderWithProviders(<CheckoutPage />)
    fireEvent.click(await screen.findByRole('radio', { name: /Envío por transportadora/ }))
    mockedCheckout.mockRejectedValue(axios409('115000.00'))
    const cotizadas = mockedQuote.mock.calls.length
    fireEvent.click(await pagarHabilitado())
    await waitFor(() =>
      expect(toast.error).toHaveBeenCalledWith(expect.stringMatching(/^El total cambió a \$\s?115\.000\. Revísalo y vuelve a pagar\.$/)),
    )
    await waitFor(() => expect(mockedQuote.mock.calls.length).toBeGreaterThan(cotizadas))
    expect(startPayment.mutate).not.toHaveBeenCalled()
  })

  it('sin direcciones lo explica; agregar una la guarda y cotiza con ella', async () => {
    mockedAddresses.mockResolvedValue([])
    vi.mocked(getDivipola).mockResolvedValue({
      source: 'DANE',
      updated: '2025-01-24',
      departments: [{ code: '52', name: 'Nariño', municipalities: [{ code: '52001', name: 'Pasto' }] }],
    })
    renderWithProviders(<CheckoutPage />)
    expect(await screen.findByText(/Agrega una dirección para ver cuánto cuesta el envío/)).toBeInTheDocument()
    expect(screen.queryByText(/Administrar/)).not.toBeInTheDocument()
    await waitFor(() => expect(mockedQuote).toHaveBeenCalledWith({ address_id: null }))

    fireEvent.click(screen.getByRole('button', { name: 'Agregar dirección' }))
    const form = screen.getByRole('form', { name: 'Nueva dirección' })
    fireEvent.click(within(form).getByRole('button', { name: 'Cancelar' }))
    expect(screen.queryByRole('form', { name: 'Nueva dirección' })).not.toBeInTheDocument()

    fireEvent.click(screen.getByRole('button', { name: 'Agregar dirección' }))
    fireEvent.change(screen.getByLabelText('¿Quién recibe?'), { target: { value: 'Carmen' } })
    fireEvent.change(screen.getByLabelText('Teléfono de quien recibe'), { target: { value: '3001234567' } })
    await waitFor(() => expect(screen.getByRole('option', { name: 'Pasto' })).toBeInTheDocument())
    fireEvent.change(screen.getByLabelText('Municipio'), { target: { value: '52001' } })
    fireEvent.change(screen.getByLabelText('Dirección'), { target: { value: 'Calle 18 # 25-30' } })
    vi.mocked(createAddress).mockResolvedValue(direccion({ id: 'nueva' }))
    mockedAddresses.mockResolvedValue([direccion({ id: 'nueva' })])
    fireEvent.click(screen.getByRole('button', { name: 'Guardar dirección' }))
    await waitFor(() => expect(mockedQuote).toHaveBeenCalledWith({ address_id: 'nueva' }))
    expect(screen.getByText(/Administrar mis direcciones/)).toBeInTheDocument()
  })

  it('si la cotización falla, lo dice y deja reintentar', async () => {
    mockedQuote.mockRejectedValueOnce(new Error('La dirección no existe.'))
    renderWithProviders(<CheckoutPage />)
    expect(await screen.findByText('La dirección no existe.')).toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: 'Reintentar' }))
    expect(await screen.findByRole('radio', { name: /Recoger en persona/ })).toBeInTheDocument()
  })
})
