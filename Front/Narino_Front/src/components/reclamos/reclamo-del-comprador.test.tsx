import { beforeEach, describe, expect, it, vi } from 'vitest'
import { act, fireEvent, screen, waitFor } from '@testing-library/react'
import { toast } from 'sonner'

import { openClaim, sendRefundAccount } from '@/api/claims.api'
import { ReclamoDelComprador } from '@/components/reclamos/reclamo-del-comprador'
import { TengoUnProblema } from '@/components/reclamos/tengo-un-problema'
import { makeClaim, makeShipment } from '@/test/fixtures'
import { renderWithProviders } from '@/test/render'
import type { Claim, ClaimReasonOption, Shipment } from '@/types'

vi.mock('@/api/claims.api', () => ({ openClaim: vi.fn(), sendRefundAccount: vi.fn() }))
vi.mock('sonner', () => ({ toast: { success: vi.fn(), error: vi.fn() } }))

const png = (n = 0) => new File(['x'], `f${n}.png`, { type: 'image/png' })
const ENTREGADO: ClaimReasonOption[] = [
  { code: 'NO_LLEGO', label: 'No ha llegado' },
  { code: 'DANADA', label: 'Llegó dañada' },
  { code: 'NO_CORRESPONDE', label: 'No corresponde a la descripción' },
  { code: 'RETRACTO', label: 'Quiero devolverla' },
]

const reclamo = (claim: Partial<Claim>) =>
  renderWithProviders(<ReclamoDelComprador envio={makeShipment({ claim: makeClaim(claim) })} />)
const problema = (overrides: Partial<Shipment> = {}) =>
  renderWithProviders(<TengoUnProblema envio={makeShipment({ claim_reasons: ENTREGADO, ...overrides })} />)

describe('ReclamoDelComprador', () => {
  beforeEach(() => vi.clearAllMocks())

  it('sin reclamo no muestra nada', () => {
    const { container } = renderWithProviders(<ReclamoDelComprador envio={makeShipment()} />)
    expect(container.querySelector('section')).toBeNull()
  })

  it('abierto: qué reportó, sus fotos (solo enlaces http) y que la administración lo revisa', () => {
    reclamo({ photos: ['https://cdn.test/1.jpg', 'javascript:alert(1)'] })
    expect(screen.getByText('Reportaste: Llegó dañada')).toBeInTheDocument()
    expect(screen.getByText('Abierto')).toBeInTheDocument()
    expect(screen.getByText('El marco llegó partido.')).toBeInTheDocument()
    expect(screen.getAllByRole('link')).toHaveLength(1)
    expect(screen.getByRole('link', { name: 'Tus fotos: foto 1' })).toHaveAttribute('href', 'https://cdn.test/1.jpg')
    expect(screen.getByText('La administración lo revisa y te avisa la decisión.')).toBeInTheDocument()
  })

  it('una cancelación y un retracto dicen qué sigue', () => {
    const { unmount } = reclamo({ reason: 'CANCELAR', reason_display: 'Quiero cancelar el pedido', description: '' })
    expect(screen.getByText(/Le pedimos a Ana Barniz que acepte cancelar tu pedido/)).toBeInTheDocument()
    unmount()
    const otro = reclamo({ reason: 'RETRACTO', return_address: 'Calle 20 # 30-10' })
    expect(screen.getByText(/Devuelve la obra a Calle 20 # 30-10\. El envío de la devolución lo pagas tú\. Te devolvemos \$\s?112\.000/)).toBeInTheDocument()
    otro.unmount()
    reclamo({ reason: 'RETRACTO' })
    expect(screen.getByText(/Ana Barniz nos va a dar la dirección/)).toBeInTheDocument()
  })

  it('por reembolsar, reembolsado y resuelto a favor del artista, con la razón', () => {
    const a = reclamo({ status: 'POR_REEMBOLSAR', status_display: 'Por reembolsar' })
    expect(screen.getByText(/Te devolvemos \$\s?112\.000 y te enviamos la referencia\./)).toBeInTheDocument()
    a.unmount()
    const b = reclamo({ status: 'POR_REEMBOLSAR', needs_refund_account: true, refund_account: 'Nequi •••• 4567' })
    expect(screen.getByText(/por transferencia a Nequi •••• 4567\./)).toBeInTheDocument()
    expect(screen.queryByRole('form', { name: 'Cuenta para el reembolso' })).not.toBeInTheDocument()
    b.unmount()
    const c = reclamo({ status: 'REEMBOLSADO', refund_method: 'WOMPI', refund_reference: 'w-1' })
    expect(screen.getByText(/por Wompi, al mismo medio con que pagaste · referencia w-1\./)).toBeInTheDocument()
    c.unmount()
    const d = reclamo({ status: 'REEMBOLSADO', refund_method: 'TRANSFERENCIA', refund_reference: 't-1' })
    expect(screen.getByText(/por transferencia · referencia t-1\./)).toBeInTheDocument()
    d.unmount()
    reclamo({ status: 'RECHAZADO', decision_note: 'La guía dice entregada.' })
    expect(screen.getByText('La administración lo resolvió a favor de Ana Barniz.')).toBeInTheDocument()
    expect(screen.getByText('Razón: La guía dice entregada.')).toBeInTheDocument()
  })

  describe('la cuenta del reembolso', () => {
    const conCuenta = () => reclamo({ status: 'POR_REEMBOLSAR', needs_refund_account: true, refund_account: '' })
    const llenar = () => {
      fireEvent.change(screen.getByLabelText('Titular'), { target: { value: 'Carmen Rosero' } })
      fireEvent.change(screen.getByLabelText('Número de documento'), { target: { value: '1085123456' } })
      fireEvent.change(screen.getByLabelText('Banco'), { target: { value: 'Bancolombia' } })
      fireEvent.change(screen.getByLabelText('Tipo de cuenta'), { target: { value: 'AHORROS' } })
      fireEvent.change(screen.getByLabelText('Número de cuenta'), { target: { value: '12345678901' } })
    }

    it('la pide con las reglas de los datos de pago y la manda una sola vez aunque toquen dos veces', async () => {
      let responder: (s: Shipment) => void = () => {}
      vi.mocked(sendRefundAccount).mockReturnValueOnce(new Promise<Shipment>((r) => { responder = r }))
      conCuenta()
      expect(screen.getByText(/Te devolvemos \$\s?112\.000 por transferencia: escribe la cuenta/)).toBeInTheDocument()
      expect(
        screen.getByText(
          'Solo la ve la administración, para hacerte la transferencia. Cuando te la hagamos, borramos los datos y guardamos solo los últimos 4 dígitos.',
        ),
      ).toBeInTheDocument()
      fireEvent.click(screen.getByRole('button', { name: 'Guardar la cuenta' }))
      expect(await screen.findByText('Escribe el nombre del titular.')).toBeInTheDocument()
      llenar()
      const boton = screen.getByRole('button', { name: 'Guardar la cuenta' })
      fireEvent.click(boton)
      fireEvent.click(boton)
      await waitFor(() => expect(sendRefundAccount).toHaveBeenCalledTimes(1))
      expect(vi.mocked(sendRefundAccount).mock.lastCall![1]).toEqual(expect.objectContaining({
        holder_name: 'Carmen Rosero', method: 'BANCO', account_number: '12345678901',
      }))
      await act(async () => responder(makeShipment()))
      await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Guardamos tu cuenta. Te avisamos cuando hagamos la transferencia.'))
    })

    it('con Nequi pide el celular; si falla, dice por qué', async () => {
      vi.mocked(sendRefundAccount).mockRejectedValueOnce({ isAxiosError: true, response: { status: 400, data: { detail: 'Este reembolso no necesita una cuenta.' } } })
      conCuenta()
      fireEvent.change(screen.getByLabelText('¿Dónde recibes el reembolso?'), { target: { value: 'NEQUI' } })
      fireEvent.change(screen.getByLabelText('Titular'), { target: { value: 'Carmen' } })
      fireEvent.change(screen.getByLabelText('Número de documento'), { target: { value: '1085123456' } })
      fireEvent.change(screen.getByLabelText('Celular de Nequi'), { target: { value: '3001234567' } })
      fireEvent.click(screen.getByRole('button', { name: 'Guardar la cuenta' }))
      await waitFor(() => expect(toast.error).toHaveBeenCalledWith('Este reembolso no necesita una cuenta.'))
    })
  })
})

describe('TengoUnProblema', () => {
  beforeEach(() => vi.clearAllMocks())

  it('sin motivos para reportar no aparece (tampoco en «Mis ventas», que no los trae)', () => {
    const { unmount } = renderWithProviders(<TengoUnProblema envio={makeShipment()} />)
    expect(screen.queryByRole('button', { name: 'Tengo un problema' })).not.toBeInTheDocument()
    unmount()
    renderWithProviders(<TengoUnProblema envio={makeShipment({ claim_reasons: undefined })} />)
    expect(screen.queryByRole('button', { name: 'Tengo un problema' })).not.toBeInTheDocument()
  })

  it('pide el motivo, qué pasó y revisa las fotos antes de enviar', async () => {
    problema()
    fireEvent.click(screen.getByRole('button', { name: 'Tengo un problema' }))
    fireEvent.click(screen.getByRole('button', { name: 'Enviar' }))
    expect(screen.getByText('Elige qué pasó.')).toBeInTheDocument()
    fireEvent.click(screen.getByLabelText('Llegó dañada'))
    fireEvent.click(screen.getByRole('button', { name: 'Enviar' }))
    expect(screen.getByText('Cuéntanos qué pasó.')).toBeInTheDocument()
    fireEvent.change(screen.getByLabelText('Fotos (opcional, hasta 5)'), { target: { files: [0, 1, 2, 3, 4, 5].map(png) } })
    fireEvent.click(screen.getByRole('button', { name: 'Enviar' }))
    expect(screen.getByText('Puedes adjuntar hasta 5 fotos.')).toBeInTheDocument()
    fireEvent.change(screen.getByLabelText('Fotos (opcional, hasta 5)'), { target: { files: [new File(['x'], 'a.pdf', { type: 'application/pdf' })] } })
    fireEvent.click(screen.getByRole('button', { name: 'Enviar' }))
    expect(screen.getByText('La imagen debe ser JPEG, PNG, WebP o HEIC.')).toBeInTheDocument()
    // Un navegador que no da la lista de archivos cuenta como ninguna foto
    fireEvent.change(screen.getByLabelText('Fotos (opcional, hasta 5)'), { target: { files: null } })
    fireEvent.click(screen.getByRole('button', { name: 'Enviar' }))
    expect(screen.queryByText('La imagen debe ser JPEG, PNG, WebP o HEIC.')).not.toBeInTheDocument()
    expect(openClaim).not.toHaveBeenCalled()
  })

  it('envía una sola vez aunque toquen dos veces, con lo escrito sin espacios de sobra', async () => {
    let responder: (s: Shipment) => void = () => {}
    vi.mocked(openClaim).mockReturnValueOnce(new Promise<Shipment>((r) => { responder = r }))
    problema()
    fireEvent.click(screen.getByRole('button', { name: 'Tengo un problema' }))
    fireEvent.click(screen.getByLabelText('Llegó dañada'))
    fireEvent.change(screen.getByLabelText('Cuéntanos qué pasó'), { target: { value: '  El marco llegó partido  ' } })
    const foto = png()
    fireEvent.change(screen.getByLabelText('Fotos (opcional, hasta 5)'), { target: { files: [foto] } })
    const boton = screen.getByRole('button', { name: 'Enviar' })
    fireEvent.click(boton)
    fireEvent.click(boton)
    await waitFor(() => expect(openClaim).toHaveBeenCalledTimes(1))
    expect(openClaim).toHaveBeenCalledWith('s1', { reason: 'DANADA', description: 'El marco llegó partido', photos: [foto] })
    expect(await screen.findByRole('button', { name: 'Enviando…' })).toBeDisabled()
    await act(async () => responder(makeShipment()))
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Recibimos tu reporte.'))
    expect(screen.queryByRole('form', { name: 'Tengo un problema' })).not.toBeInTheDocument()
  })

  it('el retracto no necesita explicación y dice quién paga la devolución', async () => {
    vi.mocked(openClaim).mockResolvedValueOnce(makeShipment())
    problema()
    fireEvent.click(screen.getByRole('button', { name: 'Tengo un problema' }))
    fireEvent.click(screen.getByLabelText('Quiero devolverla'))
    expect(screen.getByText(/sin dar razones hasta 5 días hábiles después de recibirla/)).toBeInTheDocument()
    expect(screen.getByLabelText('Cuéntanos qué pasó (opcional)')).toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: 'Enviar' }))
    await waitFor(() => expect(openClaim).toHaveBeenCalledWith('s1', { reason: 'RETRACTO', description: '', photos: [] }))
  })

  it('antes del despacho solo pide cancelar, ya elegido, sin explicación ni fotos', async () => {
    vi.mocked(openClaim).mockResolvedValueOnce(makeShipment())
    problema({ claim_reasons: [{ code: 'CANCELAR', label: 'Quiero cancelar el pedido' }] })
    fireEvent.click(screen.getByRole('button', { name: 'Tengo un problema' }))
    expect(screen.getByLabelText('Quiero cancelar el pedido')).toBeChecked()
    expect(screen.queryByLabelText(/Cuéntanos qué pasó/)).not.toBeInTheDocument()
    expect(screen.getByText(/Si ya pasó su plazo de despacho, se cancela de una vez/)).toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: 'Pedir la cancelación' }))
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Enviamos tu solicitud de cancelación.'))
  })

  it('al cambiar a cancelar no revisa ni manda las fotos ni lo escrito, que ya no se ven', async () => {
    vi.mocked(openClaim).mockResolvedValueOnce(makeShipment())
    problema({
      claim_reasons: [
        { code: 'NO_LLEGO', label: 'No ha llegado' },
        { code: 'CANCELAR', label: 'Quiero cancelar el pedido' },
      ],
    })
    fireEvent.click(screen.getByRole('button', { name: 'Tengo un problema' }))
    fireEvent.click(screen.getByLabelText('No ha llegado'))
    fireEvent.change(screen.getByLabelText('Cuéntanos qué pasó'), { target: { value: 'Nada' } })
    fireEvent.change(screen.getByLabelText('Fotos (opcional, hasta 5)'), { target: { files: [0, 1, 2, 3, 4, 5].map(png) } })
    fireEvent.click(screen.getByLabelText('Quiero cancelar el pedido'))
    fireEvent.click(screen.getByRole('button', { name: 'Pedir la cancelación' }))
    await waitFor(() => expect(openClaim).toHaveBeenCalledTimes(1))
    expect(openClaim).toHaveBeenCalledWith('s1', { reason: 'CANCELAR', description: '', photos: [] })
    expect(screen.queryByText('Puedes adjuntar hasta 5 fotos.')).not.toBeInTheDocument()
  })

  it('si falla dice por qué y deja el formulario; «Cancelar» lo cierra', async () => {
    vi.mocked(openClaim).mockRejectedValueOnce({ isAxiosError: true, response: { status: 400, data: { detail: 'El plazo para reportar un problema con este pedido terminó.' } } })
    problema()
    fireEvent.click(screen.getByRole('button', { name: 'Tengo un problema' }))
    fireEvent.click(screen.getByLabelText('No ha llegado'))
    fireEvent.change(screen.getByLabelText('Cuéntanos qué pasó'), { target: { value: 'Nada' } })
    fireEvent.click(screen.getByRole('button', { name: 'Enviar' }))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('El plazo para reportar un problema con este pedido terminó.'))
    fireEvent.click(screen.getByRole('button', { name: 'Cancelar' }))
    expect(screen.getByRole('button', { name: 'Tengo un problema' })).toBeInTheDocument()
  })
})
