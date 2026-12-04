import { beforeEach, describe, expect, it, vi } from 'vitest'
import { act, fireEvent, screen, waitFor, within } from '@testing-library/react'
import { toast } from 'sonner'

import { acceptCancel, confirmReturnReceived, respondClaim, setReturnAddress } from '@/api/claims.api'
import { ReclamoDelVendedor } from '@/components/reclamos/reclamo-del-vendedor'
import { makeClaim, makeShipment } from '@/test/fixtures'
import { renderWithProviders } from '@/test/render'
import type { Claim, Shipment } from '@/types'

vi.mock('@/api/claims.api', () => ({
  acceptCancel: vi.fn(),
  confirmReturnReceived: vi.fn(),
  respondClaim: vi.fn(),
  setReturnAddress: vi.fn(),
}))
vi.mock('sonner', () => ({ toast: { success: vi.fn(), error: vi.fn() } }))

const png = (n = 0) => new File(['x'], `f${n}.png`, { type: 'image/png' })
const mostrar = (claim: Partial<Claim>) =>
  renderWithProviders(<ReclamoDelVendedor envio={makeShipment({ claim: makeClaim(claim) })} />)
const pendiente = () => {
  let responder: (s: Shipment) => void = () => {}
  const promesa = new Promise<Shipment>((r) => { responder = r })
  return { promesa, responder: (s: Shipment) => responder(s) }
}

describe('ReclamoDelVendedor', () => {
  beforeEach(() => vi.clearAllMocks())

  it('sin reclamo no muestra nada', () => {
    const { container } = renderWithProviders(<ReclamoDelVendedor envio={makeShipment()} />)
    expect(container.querySelector('section')).toBeNull()
  })

  it('acepta la cancelación una sola vez aunque confirmen dos veces', async () => {
    const { promesa, responder } = pendiente()
    vi.mocked(acceptCancel).mockReturnValueOnce(promesa)
    mostrar({ reason: 'CANCELAR', reason_display: 'Quiero cancelar el pedido', description: '' })
    expect(screen.getByText(/Pidió cancelar antes del despacho: no lo despaches todavía/)).toBeInTheDocument()
    expect(screen.queryByRole('button', { name: 'Contar tu versión' })).not.toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: 'Aceptar la cancelación' }))
    const dialogo = screen.getByRole('alertdialog')
    const confirmar = within(dialogo).getByRole('button', { name: 'Aceptar la cancelación' })
    fireEvent.click(confirmar)
    fireEvent.click(confirmar)
    await waitFor(() => expect(acceptCancel).toHaveBeenCalledTimes(1))
    expect(acceptCancel).toHaveBeenCalledWith('c1')
    await act(async () => responder(makeShipment()))
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Cancelamos el pedido y le avisamos al comprador.'))
    expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument()
  })

  it('si aceptar falla, dice por qué y cierra la confirmación', async () => {
    vi.mocked(acceptCancel).mockRejectedValueOnce({ isAxiosError: true, response: { status: 400, data: { detail: 'Esta solicitud de cancelación ya se resolvió.' } } })
    mostrar({ reason: 'CANCELAR' })
    fireEvent.click(screen.getByRole('button', { name: 'Aceptar la cancelación' }))
    fireEvent.click(within(screen.getByRole('alertdialog')).getByRole('button', { name: 'Aceptar la cancelación' }))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('Esta solicitud de cancelación ya se resolvió.'))
    expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: 'Aceptar la cancelación' }))
    fireEvent.click(within(screen.getByRole('alertdialog')).getByRole('button', { name: 'Cancelar' }))
    expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument()
  })

  it('retracto con dirección: «Recibí la devolución»', async () => {
    vi.mocked(confirmReturnReceived).mockResolvedValueOnce(makeShipment())
    mostrar({ reason: 'RETRACTO', reason_display: 'Quiero devolverla', description: '', return_address: 'Taller, Pasto' })
    expect(screen.getByText(/te devuelve la obra a Taller, Pasto/)).toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: 'Recibí la devolución' }))
    fireEvent.click(within(screen.getByRole('alertdialog')).getByRole('button', { name: 'Recibí la devolución' }))
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Registramos la devolución.'))
  })

  it('retracto sin dirección: la escribe, una sola vez aunque toquen dos veces', async () => {
    const { promesa, responder } = pendiente()
    vi.mocked(setReturnAddress).mockReturnValueOnce(promesa)
    mostrar({ reason: 'RETRACTO', description: '' })
    fireEvent.click(screen.getByRole('button', { name: 'Dársela al comprador' }))
    expect(screen.getByText('Escribe la dirección de devolución.')).toBeInTheDocument()
    fireEvent.change(screen.getByLabelText('Dirección de devolución: a dónde te la devuelven'), { target: { value: ' Calle 5 # 6-7 ' } })
    const boton = screen.getByRole('button', { name: 'Dársela al comprador' })
    fireEvent.click(boton)
    fireEvent.click(boton)
    await waitFor(() => expect(setReturnAddress).toHaveBeenCalledTimes(1))
    expect(setReturnAddress).toHaveBeenCalledWith('c1', 'Calle 5 # 6-7')
    await act(async () => responder(makeShipment()))
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Le dimos la dirección al comprador.'))
  })

  describe('su versión', () => {
    it('la pide con texto o fotos, revisa las fotos y la manda una sola vez', async () => {
      const { promesa, responder } = pendiente()
      vi.mocked(respondClaim).mockReturnValueOnce(promesa)
      mostrar({ photos: ['https://cdn.test/c.jpg'] })
      expect(screen.getByRole('link', { name: 'Fotos del comprador: foto 1' })).toBeInTheDocument()
      expect(screen.getByText(/La administración lo revisa\. Mientras tanto, tu pago de esta venta queda retenido\./)).toBeInTheDocument()
      fireEvent.click(screen.getByRole('button', { name: 'Contar tu versión' }))
      fireEvent.click(screen.getByRole('button', { name: 'Enviar a la administración' }))
      expect(screen.getByText('Escribe tu versión o adjunta una foto.')).toBeInTheDocument()
      fireEvent.change(screen.getByLabelText('Fotos (opcional, hasta 3)'), { target: { files: [0, 1, 2, 3].map(png) } })
      fireEvent.click(screen.getByRole('button', { name: 'Enviar a la administración' }))
      expect(screen.getByText('Puedes adjuntar hasta 3 fotos.')).toBeInTheDocument()
      const foto = png()
      fireEvent.change(screen.getByLabelText('Fotos (opcional, hasta 3)'), { target: { files: [foto] } })
      fireEvent.change(screen.getByLabelText('Tu versión'), { target: { value: ' La guía dice entregada ' } })
      const boton = screen.getByRole('button', { name: 'Enviar a la administración' })
      fireEvent.click(boton)
      fireEvent.click(boton)
      await waitFor(() => expect(respondClaim).toHaveBeenCalledTimes(1))
      expect(respondClaim).toHaveBeenCalledWith('c1', { response: 'La guía dice entregada', photos: [foto] })
      await act(async () => responder(makeShipment()))
      await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Le pasamos tu versión a la administración.'))
      expect(screen.getByRole('button', { name: 'Contar tu versión' })).toBeInTheDocument()
    })

    it('ya contada se ve, con sus fotos, y se puede cambiar o dejar como está', () => {
      mostrar({
        reason: 'NO_LLEGO',
        artist_response: 'Va en camino',
        artist_photos: ['https://cdn.test/a.jpg'],
        artist_responded_at: '2026-12-08T10:00:00-05:00',
      })
      expect(screen.getByText('Tu versión: Va en camino')).toBeInTheDocument()
      expect(screen.getByRole('link', { name: 'Tus fotos: foto 1' })).toBeInTheDocument()
      fireEvent.click(screen.getByRole('button', { name: 'Cambiar tu versión' }))
      expect(screen.getByLabelText('Tu versión')).toHaveValue('Va en camino')
      // Al cambiarla ve las fotos que ya mandó y que las nuevas las reemplazan
      const formulario = screen.getByRole('form', { name: 'Tu versión para la administración' })
      expect(within(formulario).getByRole('link', { name: 'Tus fotos: foto 1' })).toBeInTheDocument()
      expect(within(formulario).getByText('Si adjuntas fotos nuevas, reemplazan a estas.')).toBeInTheDocument()
      fireEvent.click(screen.getByRole('button', { name: 'Cancelar' }))
      expect(screen.getByRole('button', { name: 'Cambiar tu versión' })).toBeInTheDocument()
    })

    it('solo con fotos dice «Tu versión» sin texto', () => {
      mostrar({ artist_response: '', artist_responded_at: '2026-12-08T10:00:00-05:00' })
      expect(screen.getByText('Tu versión')).toBeInTheDocument()
      expect(screen.queryByRole('link')).not.toBeInTheDocument()
      // Un navegador que no da la lista de archivos cuenta como ninguna foto
      fireEvent.click(screen.getByRole('button', { name: 'Cambiar tu versión' }))
      expect(screen.queryByText('Si adjuntas fotos nuevas, reemplazan a estas.')).not.toBeInTheDocument()
      fireEvent.change(screen.getByLabelText('Fotos (opcional, hasta 3)'), { target: { files: null } })
      fireEvent.click(screen.getByRole('button', { name: 'Enviar a la administración' }))
      expect(screen.getByText('Escribe tu versión o adjunta una foto.')).toBeInTheDocument()
    })
  })

  it('cerrado: en qué quedó, con la razón', () => {
    const casos: [Partial<Claim>, string][] = [
      [{ status: 'RECHAZADO', decision_note: 'Bien embalada.' }, 'La administración lo resolvió a tu favor: tu pago de esta venta sigue su curso.'],
      [{ status: 'POR_REEMBOLSAR', reason: 'CANCELAR' }, 'Se canceló el pedido: no lo despaches. La obra vuelve a estar disponible.'],
      [{ status: 'POR_REEMBOLSAR', reason: 'RETRACTO', returned_at: '2026-12-08T10:00:00-05:00' }, 'Confirmaste que recibiste la obra. La obra vuelve a estar disponible.'],
      [{ status: 'REEMBOLSADO' }, 'Se resolvió a favor del comprador: le devolvemos su dinero y tu pago de esta venta se anuló.'],
    ]
    for (const [claim, texto] of casos) {
      const { unmount } = mostrar(claim)
      expect(screen.getByText(texto)).toBeInTheDocument()
      expect(screen.queryByRole('button')).not.toBeInTheDocument()
      unmount()
    }
    mostrar({ status: 'RECHAZADO', decision_note: 'Bien embalada.' })
    expect(screen.getByText('Razón: Bien embalada.')).toBeInTheDocument()
  })
})
