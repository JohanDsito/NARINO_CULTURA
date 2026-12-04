import { beforeEach, describe, expect, it, vi } from 'vitest'
import { fireEvent, screen, waitFor, within } from '@testing-library/react'
import { toast } from 'sonner'

import { confirmReceived } from '@/api/shipping.api'
import { EnvioDelComprador } from '@/components/orders/envio-del-comprador'
import { makeClaim, makeShipment } from '@/test/fixtures'
import { renderWithProviders } from '@/test/render'
import type { Shipment } from '@/types'

vi.mock('@/api/shipping.api', () => ({ confirmReceived: vi.fn() }))
vi.mock('sonner', () => ({ toast: { success: vi.fn(), error: vi.fn() } }))

const mostrar = (overrides: Partial<Shipment> = {}) =>
  renderWithProviders(
    <ul>
      <EnvioDelComprador shipment={makeShipment(overrides)} />
    </ul>,
  )

describe('EnvioDelComprador', () => {
  beforeEach(() => vi.clearAllMocks())

  it('por despachar: a dónde va, el costo y hasta cuándo se despacha; sin «Recibí mi obra»', () => {
    mostrar({ neighborhood: 'Centro', dispatch_due_date: '2026-12-11' })
    expect(screen.getByText(/Ana Barniz · Envío por transportadora · \$\s?12\.000/)).toBeInTheDocument()
    expect(screen.getByText('Por despachar')).toBeInTheDocument()
    expect(screen.getByText('Para Carmen · Carrera 6 # 12-40, Centro · Ipiales, Nariño')).toBeInTheDocument()
    expect(screen.getByText('El artista la despacha a más tardar el 11 de diciembre.')).toBeInTheDocument()
    expect(screen.queryByRole('button', { name: 'Recibí mi obra' })).not.toBeInTheDocument()
  })

  it('enviada: transportadora, guía, seguimiento y comprobante (solo enlaces http)', () => {
    mostrar({
      status: 'ENVIADO',
      carrier: 'ENVIA',
      carrier_display: 'Envía',
      tracking_number: '014-123',
      tracking_url: 'https://envia.co/r/014-123',
      proof_image_url: 'https://cdn.test/guia.jpg',
      shipped_at: '2026-12-05T15:00:00-05:00',
    })
    expect(screen.getByText(/Envía · guía 014-123 · enviada el 5 de diciembre/)).toBeInTheDocument()
    expect(screen.getByRole('link', { name: 'Seguir el envío' })).toHaveAttribute('href', 'https://envia.co/r/014-123')
    expect(screen.getByRole('link', { name: 'Ver comprobante' })).toHaveAttribute('href', 'https://cdn.test/guia.jpg')
    expect(screen.getByRole('button', { name: 'Recibí mi obra' })).toBeInTheDocument()
  })

  it('una guía sin enlaces válidos ni fecha se muestra sin ellos', () => {
    mostrar({ status: 'ENVIADO', carrier: 'OTRA', carrier_display: 'Otra', tracking_number: 'X1', tracking_url: 'javascript:alert(1)' })
    expect(screen.getByText('Otra · guía X1')).toBeInTheDocument()
    expect(screen.queryByRole('link')).not.toBeInTheDocument()
  })

  it('para recoger: gratis, el punto con su horario y el código mientras no se entregue', () => {
    mostrar({
      method: 'RECOGER',
      cost: '0.00',
      pickup_address: 'Taller, Calle 18 # 25-30',
      pickup_schedule: 'Sábados',
      pickup_code: 'ABC234',
      dispatch_due_date: '2026-12-09',
    })
    expect(screen.getByText(/Recoger en persona · Gratis/)).toBeInTheDocument()
    expect(screen.getByText('Recoges en Taller, Calle 18 # 25-30 · Sábados')).toBeInTheDocument()
    expect(screen.getByText('El artista la tiene lista a más tardar el 9 de diciembre.')).toBeInTheDocument()
    expect(screen.getByText('ABC234')).toBeInTheDocument()
  })

  it('para recoger sin pagar: no muestra el punto ni el código', () => {
    mostrar({ method: 'RECOGER', cost: '0.00', pickup_address: null })
    expect(screen.queryByText(/Recoges en/)).not.toBeInTheDocument()
    expect(screen.queryByText(/Código de entrega/)).not.toBeInTheDocument()
  })

  it('entregada: la fecha y quién la confirmó; el código ya no se muestra', () => {
    mostrar({
      method: 'RECOGER',
      cost: '0.00',
      pickup_address: 'Taller',
      pickup_schedule: '',
      pickup_code: 'ABC234',
      status: 'ENTREGADO',
      delivered_at: '2026-12-10T10:00:00-05:00',
      delivery_confirmed_by: 'ARTISTA',
    })
    expect(screen.getByText('Recoges en Taller')).toBeInTheDocument()
    expect(screen.getByText('Entregada el 10 de diciembre. El artista confirmó la entrega con tu código.')).toBeInTheDocument()
    expect(screen.queryByText('ABC234')).not.toBeInTheDocument()
  })

  it('con un reclamo: sin la insignia del envío, con la fecha de entrega y sin el código', () => {
    // Una obra entregada y reembolsada por «Llegó dañada»: el envío queda cancelado, pero sí la recibió
    mostrar({
      status: 'CANCELADO',
      delivered_at: '2026-12-04T10:00:00-05:00',
      delivery_confirmed_by: 'COMPRADOR',
      claim: makeClaim({ status: 'REEMBOLSADO', status_display: 'Reembolsado' }),
    })
    expect(screen.queryByText('Cancelado')).not.toBeInTheDocument()
    expect(screen.getByText('Reembolsado')).toBeInTheDocument()
    expect(screen.getByText('Entregada el 4 de diciembre. Confirmaste que la recibiste.')).toBeInTheDocument()
  })

  it('el código para recoger solo se muestra por despachar o lista para recoger', () => {
    const recoger = { method: 'RECOGER' as const, pickup_address: 'Taller', pickup_code: 'ABC234' }
    for (const status of ['LISTO_PARA_RECOGER', 'EN_RECLAMO', 'CANCELADO'] as const) {
      const { unmount } = mostrar({ ...recoger, status })
      if (status === 'LISTO_PARA_RECOGER') expect(screen.getByText('ABC234')).toBeInTheDocument()
      else expect(screen.queryByText('ABC234'), status).not.toBeInTheDocument()
      unmount()
    }
  })

  it('un estado que no conoce, o una entrega sin quién, no rompen la tarjeta', () => {
    mostrar({ status: 'DEVUELTO' as Shipment['status'], delivered_at: null })
    expect(screen.getByText('DEVUELTO')).toBeInTheDocument()
    mostrar({ status: 'ENTREGADO', delivered_at: '2026-12-10T10:00:00-05:00', delivery_confirmed_by: '' })
    expect(screen.getByText('Entregada el 10 de diciembre.', { exact: false })).toBeInTheDocument()
  })

  it('«Recibí mi obra» pide confirmar; al confirmar, lo registra y lo agradece', async () => {
    vi.mocked(confirmReceived).mockResolvedValue(makeShipment({ status: 'ENTREGADO' }))
    mostrar({ status: 'LISTO_PARA_RECOGER', method: 'RECOGER', cost: '0.00' })
    fireEvent.click(screen.getByRole('button', { name: 'Recibí mi obra' }))
    expect(screen.getByText('¿Ya tienes tu obra?')).toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: 'Cancelar' }))
    expect(confirmReceived).not.toHaveBeenCalled()

    fireEvent.click(screen.getByRole('button', { name: 'Recibí mi obra' }))
    fireEvent.click(within(screen.getByRole('alertdialog')).getByRole('button', { name: 'Recibí mi obra' }))
    await waitFor(() => expect(confirmReceived).toHaveBeenCalledWith('s1'))
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('¡Gracias! Confirmamos que recibiste tu obra.'))
    expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument()
  })

  it('si el servidor rechaza la confirmación, lo avisa', async () => {
    vi.mocked(confirmReceived).mockRejectedValue(new Error('Este pedido ya no se puede marcar como recibido.'))
    mostrar({ status: 'ENVIADO' })
    fireEvent.click(screen.getByRole('button', { name: 'Recibí mi obra' }))
    fireEvent.click(within(screen.getByRole('alertdialog')).getByRole('button', { name: 'Recibí mi obra' }))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('Este pedido ya no se puede marcar como recibido.'))
    expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument()
  })
})
