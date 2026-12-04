import { beforeEach, describe, expect, it, vi } from 'vitest'
import { fireEvent, screen, waitFor } from '@testing-library/react'
import { toast } from 'sonner'

import { confirmWithCode, markReady, markShipped } from '@/api/shipping.api'
import { EnvioDelVendedor } from '@/components/artist/envio-del-vendedor'
import { makeShipment } from '@/test/fixtures'
import { renderWithProviders } from '@/test/render'
import type { Sale, Shipment } from '@/types'

vi.mock('@/api/shipping.api', () => ({ markShipped: vi.fn(), markReady: vi.fn(), confirmWithCode: vi.fn() }))
vi.mock('sonner', () => ({ toast: { success: vi.fn(), error: vi.fn() } }))

const venta = (envio: Partial<Shipment> = {}): Sale & { shipment: Shipment } => ({
  id: 'a1b2c3d4-0000',
  buyer: 'u1',
  total_amount: '112000.00',
  seller_amount: '112000.00',
  status: 'PAGADO',
  order_type: 'COMPRA_DIRECTA',
  items: [
    { id: 'i1', artwork: 'w1', artwork_title: 'Volcán', price: '100000.00' },
    { id: 'i2', artwork: null, price: '1.00' },
  ],
  shipments: [],
  created_at: '',
  shipment: makeShipment({ dispatch_due_date: '2026-12-11', instructions: 'Torre 2', neighborhood: 'Centro', ...envio }),
})

const mostrar = (envio: Partial<Shipment> = {}) =>
  renderWithProviders(
    <ul>
      <EnvioDelVendedor sale={venta(envio)} />
    </ul>,
  )

describe('EnvioDelVendedor', () => {
  beforeEach(() => vi.clearAllMocks())

  it('por enviar: a quién, a dónde, el plazo y lo que pagó el comprador de envío', () => {
    mostrar()
    expect(screen.getByText('Orden #A1B2C3D4 · Volcán, Obra')).toBeInTheDocument()
    expect(screen.getByText(/Envío por transportadora · el comprador pagó \$\s?12\.000 de envío/)).toBeInTheDocument()
    expect(screen.getByText('Carmen · 3001234567')).toBeInTheDocument()
    expect(screen.getByText('Carrera 6 # 12-40, Centro · Ipiales, Nariño')).toBeInTheDocument()
    expect(screen.getByText('Torre 2')).toBeInTheDocument()
    expect(screen.getByText('Despáchala a más tardar el 11 de diciembre.')).toBeInTheDocument()
  })

  it('«Marcar como enviada» valida como el backend y manda la guía con la foto', async () => {
    vi.mocked(markShipped).mockResolvedValue(makeShipment({ status: 'ENVIADO' }))
    mostrar({ neighborhood: '', instructions: '' })
    fireEvent.click(screen.getByRole('button', { name: 'Marcar como enviada' }))
    const enviar = () => fireEvent.click(screen.getAllByRole('button', { name: 'Marcar como enviada' }).at(-1)!)
    fireEvent.change(screen.getByLabelText('Enlace de seguimiento (opcional)'), { target: { value: 'ftp://x' } })
    const pdf = new File(['x'], 'guia.pdf', { type: 'application/pdf' })
    fireEvent.change(screen.getByLabelText('Foto de la guía (opcional)'), { target: { files: [pdf] } })
    enviar()
    expect(screen.getByText('Elige la transportadora.')).toBeInTheDocument()
    expect(screen.getByText('Escribe el número de guía.')).toBeInTheDocument()
    expect(screen.getByText('Escribe un enlace que empiece por http:// o https://.')).toBeInTheDocument()
    expect(screen.getByText('La imagen debe ser JPEG, PNG, WebP o HEIC.')).toBeInTheDocument()
    expect(markShipped).not.toHaveBeenCalled()

    fireEvent.change(screen.getByLabelText('Transportadora'), { target: { value: 'ENVIA' } })
    fireEvent.change(screen.getByLabelText('Número de guía'), { target: { value: ' 014-123 ' } })
    fireEvent.change(screen.getByLabelText('Enlace de seguimiento (opcional)'), { target: { value: 'https://envia.co/r/1' } })
    const foto = new File(['x'], 'guia.png', { type: 'image/png' })
    fireEvent.change(screen.getByLabelText('Foto de la guía (opcional)'), { target: { files: [foto] } })
    enviar()
    await waitFor(() =>
      expect(markShipped).toHaveBeenCalledWith('s1', {
        carrier: 'ENVIA',
        tracking_number: '014-123',
        tracking_url: 'https://envia.co/r/1',
        proof_image: foto,
      }),
    )
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Le avisamos al comprador que su obra va en camino.'))
  })

  it('sin foto ni enlace también se marca; si el servidor rechaza, lo avisa; cancelar cierra', async () => {
    vi.mocked(markShipped).mockRejectedValueOnce(new Error('Este envío ya se despachó.')).mockReturnValueOnce(new Promise(() => {}))
    mostrar()
    fireEvent.click(screen.getByRole('button', { name: 'Marcar como enviada' }))
    fireEvent.change(screen.getByLabelText('Transportadora'), { target: { value: '472' } })
    fireEvent.change(screen.getByLabelText('Número de guía'), { target: { value: 'RN1' } })
    fireEvent.change(screen.getByLabelText('Foto de la guía (opcional)'), { target: { files: [] } })
    const enviar = () => fireEvent.click(screen.getAllByRole('button', { name: 'Marcar como enviada' }).at(-1)!)
    enviar()
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('Este envío ya se despachó.'))
    expect(markShipped).toHaveBeenCalledWith('s1', { carrier: '472', tracking_number: 'RN1', tracking_url: '', proof_image: null })
    enviar()
    expect(await screen.findByRole('button', { name: 'Guardando…' })).toBeDisabled()
    fireEvent.click(screen.getByRole('button', { name: 'Cancelar' }))
    expect(screen.queryByLabelText('Transportadora')).not.toBeInTheDocument()
  })

  it('enviada: muestra la guía y ya no ofrece marcarla', () => {
    mostrar({ status: 'ENVIADO', carrier: 'ENVIA', carrier_display: 'Envía', tracking_number: '014-123' })
    expect(screen.getByText('Envía · guía 014-123')).toBeInTheDocument()
    expect(screen.queryByText(/a más tardar/)).not.toBeInTheDocument()
    expect(screen.queryByRole('button')).not.toBeInTheDocument()
  })

  it('para recoger: dónde, el plazo y «Lista para recoger»', async () => {
    vi.mocked(markReady).mockResolvedValueOnce(makeShipment()).mockReturnValueOnce(new Promise(() => {}))
    mostrar({ method: 'RECOGER', cost: '0.00', recipient_name: '', recipient_phone: '', pickup_address: 'Taller' })
    expect(screen.getByText('Recoger en persona')).toBeInTheDocument()
    expect(screen.getByText('El comprador la recoge en Taller')).toBeInTheDocument()
    expect(screen.getByText('Tenla lista a más tardar el 11 de diciembre.')).toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: 'Marcar como «Lista para recoger»' }))
    await waitFor(() => expect(markReady).toHaveBeenCalledWith('s1'))
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Le avisamos al comprador que puede recoger su obra.'))
    fireEvent.click(screen.getByRole('button', { name: 'Marcar como «Lista para recoger»' }))
    expect(await screen.findByRole('button', { name: 'Guardando…' })).toBeDisabled()
  })

  it('lista para recoger: confirma con el código del comprador', async () => {
    vi.mocked(confirmWithCode)
      .mockRejectedValueOnce(new Error('El código no coincide.'))
      .mockResolvedValueOnce(makeShipment({ status: 'ENTREGADO' }))
      .mockReturnValueOnce(new Promise(() => {}))
    mostrar({ method: 'RECOGER', cost: '0.00', recipient_phone: '', status: 'LISTO_PARA_RECOGER', pickup_address: 'Taller' })
    const confirmar = () => fireEvent.click(screen.getByRole('button', { name: 'Confirmar entrega' }))
    confirmar()
    expect(screen.getByText('Escribe el código de entrega.')).toBeInTheDocument()
    fireEvent.change(screen.getByLabelText(/Código de entrega/), { target: { value: 'abc234' } })
    expect(screen.getByLabelText(/Código de entrega/)).toHaveValue('ABC234')
    // El botón va junto al código, los dos debajo de la etiqueta
    expect(screen.getByLabelText(/Código de entrega/).parentElement).toContainElement(
      screen.getByRole('button', { name: 'Confirmar entrega' }),
    )
    confirmar()
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('El código no coincide.'))
    expect(screen.queryByText('Escribe el código de entrega.')).not.toBeInTheDocument()
    confirmar()
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Listo: registramos la entrega.'))
    expect(confirmWithCode).toHaveBeenLastCalledWith('s1', 'ABC234')
    confirmar()
    expect(await screen.findByRole('button', { name: 'Confirmando…' })).toBeDisabled()
  })

  it('cerrada la venta (Ley 1581): sin teléfono ni dirección; un envío gratis no habla de lo que pagó', () => {
    mostrar({ status: 'ENTREGADO', cost: '0.00', recipient_phone: null, address_line: null, neighborhood: null, instructions: null })
    expect(screen.getByText(/Para Carmen, Ipiales\. Por la protección de datos personales/)).toBeInTheDocument()
    expect(screen.queryByText(/3001234567/)).not.toBeInTheDocument()
    expect(screen.queryByText(/pagó/)).not.toBeInTheDocument()
  })

  it('cerrada una venta para recoger: solo la explicación', () => {
    mostrar({ method: 'RECOGER', status: 'ENTREGADO', recipient_phone: null, recipient_name: '' })
    expect(
      screen.getByText('Por la protección de datos personales ya no mostramos el teléfono ni la dirección de quien recibió.'),
    ).toBeInTheDocument()
  })
})
