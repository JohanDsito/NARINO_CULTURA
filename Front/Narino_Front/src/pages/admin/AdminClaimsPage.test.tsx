import { beforeEach, describe, expect, it, vi } from 'vitest'
import { act, fireEvent, screen, waitFor, within } from '@testing-library/react'
import { toast } from 'sonner'

import { getAdminClaim, getAdminClaims, registerRefund, requestRefundAccount, resolveClaim } from '@/api/claims.api'
import AdminClaimsPage from '@/pages/admin/AdminClaimsPage'
import { makeClaim, makeShipment } from '@/test/fixtures'
import { renderWithProviders } from '@/test/render'
import type { AdminClaim, AdminClaimDetail, RefundAccount } from '@/types'

vi.mock('@/api/claims.api', () => ({
  getAdminClaims: vi.fn(),
  getAdminClaim: vi.fn(),
  resolveClaim: vi.fn(),
  requestRefundAccount: vi.fn(),
  registerRefund: vi.fn(),
}))
vi.mock('sonner', () => ({ toast: { success: vi.fn(), error: vi.fn() } }))

const fila = (o: Partial<AdminClaim> = {}): AdminClaim => ({
  ...makeClaim(),
  order_id: 'abcdef12-0000-0000-0000-000000000000',
  buyer_name: 'Carmen Rosero',
  artist_name: 'Ana Barniz',
  refund_days_left: null,
  refund_account_ready: false,
  artist_response: '',
  artist_photos: [],
  artist_responded_at: null,
  ...o,
})
const detalle = (o: Partial<AdminClaimDetail> = {}): AdminClaimDetail => {
  return {
    ...fila(),
    shipment: makeShipment({ status: 'EN_RECLAMO', carrier: 'ENVIA', carrier_display: 'Envía', tracking_number: '014', delivered_at: '2026-12-05T10:00:00-05:00' }),
    buyer_email: 'carmen@test.co',
    artist_email: 'ana@test.co',
    refund_account: null,
    ...o,
  }
}
const lista = (results: AdminClaim[]) => vi.mocked(getAdminClaims).mockResolvedValue({ count: results.length, next: null, previous: null, results })
const abrir = async (d: AdminClaimDetail, f: Partial<AdminClaim> = {}) => {
  lista([fila({ id: d.id, ...f })])
  vi.mocked(getAdminClaim).mockResolvedValue(d)
  renderWithProviders(<AdminClaimsPage />)
  fireEvent.click(await screen.findByRole('button', { name: 'Ver el reclamo' }))
  await screen.findByText('Lo que dice el comprador')
}
const CUENTA: RefundAccount = {
  holder_name: 'Carmen Rosero', document_type: 'CC', document_number: '1085123456', method: 'BANCO',
  bank_name: 'Bancolombia', account_type: 'AHORROS', account_number: '12345678901', nequi_phone: '',
}

describe('AdminClaimsPage', () => {
  beforeEach(() => vi.clearAllMocks())

  it('lista los abiertos y filtra por estado; sin reclamos lo dice', async () => {
    lista([fila({ artist_responded_at: '2026-12-08T10:00:00-05:00' })])
    renderWithProviders(<AdminClaimsPage />)
    expect(await screen.findByText('Orden #ABCDEF12 · Llegó dañada')).toBeInTheDocument()
    expect(screen.getByText(/Carmen Rosero → Ana Barniz · 7 de diciembre · \$\s?112\.000/)).toBeInTheDocument()
    expect(screen.getByText('El artista respondió.')).toBeInTheDocument()
    expect(getAdminClaims).toHaveBeenLastCalledWith('ABIERTO')
    lista([])
    fireEvent.click(screen.getByRole('button', { name: 'Todos' }))
    expect(await screen.findByText('No hay reclamos en esta lista.')).toBeInTheDocument()
    expect(getAdminClaims).toHaveBeenLastCalledWith(undefined)
  })

  it('en un retracto dice cuántos días quedan de los 30', async () => {
    lista([
      fila({ id: 'a', refund_days_left: 10 }),
      fila({ id: 'b', refund_days_left: 1 }),
      fila({ id: 'c', refund_days_left: 0 }),
      fila({ id: 'd', refund_days_left: -1 }),
      fila({ id: 'e', refund_days_left: -3 }),
    ])
    renderWithProviders(<AdminClaimsPage />)
    for (const texto of [
      'Quedan 10 días para reembolsar.',
      'Queda 1 día para reembolsar.',
      'Hoy es el último día para reembolsar.',
      'El plazo para reembolsar venció hace 1 día.',
      'El plazo para reembolsar venció hace 3 días.',
    ]) {
      expect(await screen.findByText(texto)).toBeInTheDocument()
    }
  })

  it('el detalle: las dos partes, el envío y lo que dice cada uno', async () => {
    await abrir(detalle({
      photos: ['https://cdn.test/c.jpg'],
      artist_response: 'La empaqué en doble caja',
      artist_photos: ['https://cdn.test/a.jpg'],
      artist_responded_at: '2026-12-08T10:00:00-05:00',
    }))
    expect(screen.getByText(/carmen@test\.co/)).toBeInTheDocument()
    expect(screen.getByText(/ana@test\.co/)).toBeInTheDocument()
    expect(screen.getByText(/Envío por transportadora a Carmen, Carrera 6 # 12-40, Ipiales · Envía · guía 014 · entregada el 5 de diciembre/)).toBeInTheDocument()
    expect(screen.getByText('El marco llegó partido.')).toBeInTheDocument()
    expect(screen.getByText('La empaqué en doble caja')).toBeInTheDocument()
    expect(screen.getByRole('link', { name: 'Fotos del comprador: foto 1' })).toBeInTheDocument()
    expect(screen.getByRole('link', { name: 'Fotos del artista: foto 1' })).toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: 'Cerrar' }))
    expect(screen.queryByText('Lo que dice el comprador')).not.toBeInTheDocument()
  })

  it('el detalle de casos sin todo: artista sin cuenta, sin explicación, solo fotos o sin responder', async () => {
    await abrir(detalle({
      artist_email: '', description: '', artist_responded_at: '2026-12-08T10:00:00-05:00',
      shipment: makeShipment({ method: 'RECOGER' }),
    }))
    expect(screen.getByText(/cuenta eliminada/)).toBeInTheDocument()
    expect(screen.getByText('Sin explicación (no la necesita).')).toBeInTheDocument()
    expect(screen.getByText('Solo fotos.')).toBeInTheDocument()
    expect(screen.getByText('Recoger en persona')).toBeInTheDocument()
  })

  it('una cancelación no muestra la versión del artista; un retracto, la dirección y la devolución', async () => {
    await abrir(detalle({ reason: 'CANCELAR' }))
    expect(screen.queryByText('La versión del artista')).not.toBeInTheDocument()
  })

  it('retracto con y sin dirección', async () => {
    await abrir(detalle({ reason: 'RETRACTO', return_address: 'Taller, Pasto', returned_at: '2026-12-09T10:00:00-05:00', status: 'POR_REEMBOLSAR' }))
    expect(screen.getByText(/Taller, Pasto · el artista la recibió el 9 de diciembre/)).toBeInTheDocument()
    expect(screen.getByText('Todavía no responde.')).toBeInTheDocument()
  })

  it('retracto sin dirección todavía', async () => {
    await abrir(detalle({ reason: 'RETRACTO' }))
    expect(screen.getByText(/el artista todavía no la escribe/)).toBeInTheDocument()
  })

  describe('decidir', () => {
    it('pide a favor de quién, la razón y, por Wompi, la referencia; guarda una sola vez', async () => {
      let responder: (d: AdminClaimDetail) => void = () => {}
      vi.mocked(resolveClaim).mockReturnValueOnce(new Promise((r) => { responder = r }))
      await abrir(detalle())
      const guardar = () => fireEvent.click(screen.getByRole('button', { name: 'Guardar la decisión' }))
      guardar()
      expect(screen.getByText('Elige a favor de quién.')).toBeInTheDocument()
      expect(screen.getByText('Escribe la razón de la decisión.')).toBeInTheDocument()
      fireEvent.click(screen.getByLabelText('A favor del comprador'))
      fireEvent.change(screen.getByLabelText('Razón'), { target: { value: ' Llegó rota. ' } })
      guardar()
      expect(screen.getByText('Escribe la referencia del reembolso en Wompi.')).toBeInTheDocument()
      fireEvent.change(screen.getByLabelText('Referencia del reembolso en Wompi'), { target: { value: ' w-9 ' } })
      const boton = screen.getByRole('button', { name: 'Guardar la decisión' })
      fireEvent.click(boton)
      fireEvent.click(boton)
      await waitFor(() => expect(resolveClaim).toHaveBeenCalledTimes(1))
      expect(resolveClaim).toHaveBeenCalledWith('c1', { decision: 'COMPRADOR', note: 'Llegó rota.', refund_method: 'WOMPI', refund_reference: 'w-9' })
      await act(async () => responder(detalle()))
      await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Les avisamos la decisión a los dos.'))
    })

    it('por transferencia no pide referencia; a favor del artista solo la razón', async () => {
      vi.mocked(resolveClaim).mockResolvedValue(detalle())
      await abrir(detalle())
      fireEvent.click(screen.getByLabelText('A favor del comprador'))
      fireEvent.change(screen.getByLabelText('Razón'), { target: { value: 'Se perdió' } })
      fireEvent.change(screen.getByLabelText('Cómo se reembolsa'), { target: { value: 'TRANSFERENCIA' } })
      expect(screen.getByText(/Le pedimos al comprador la cuenta/)).toBeInTheDocument()
      fireEvent.click(screen.getByRole('button', { name: 'Guardar la decisión' }))
      await waitFor(() => expect(resolveClaim).toHaveBeenLastCalledWith('c1', { decision: 'COMPRADOR', note: 'Se perdió', refund_method: 'TRANSFERENCIA', refund_reference: '' }))
      fireEvent.click(screen.getByLabelText('A favor del artista'))
      fireEvent.click(screen.getByRole('button', { name: 'Guardar la decisión' }))
      await waitFor(() => expect(resolveClaim).toHaveBeenLastCalledWith('c1', { decision: 'ARTISTA', note: 'Se perdió' }))
    })

    it('si falla dice por qué', async () => {
      vi.mocked(resolveClaim).mockRejectedValueOnce({ isAxiosError: true, response: { status: 400, data: { detail: 'Este reclamo ya se resolvió.' } } })
      await abrir(detalle())
      fireEvent.click(screen.getByLabelText('A favor del artista'))
      fireEvent.change(screen.getByLabelText('Razón'), { target: { value: 'x' } })
      fireEvent.click(screen.getByRole('button', { name: 'Guardar la decisión' }))
      await waitFor(() => expect(toast.error).toHaveBeenCalledWith('Este reclamo ya se resolvió.'))
    })
  })

  describe('reembolsar', () => {
    it('pide la cuenta al comprador y registra por Wompi con la referencia', async () => {
      let responder: (d: AdminClaimDetail) => void = () => {}
      vi.mocked(requestRefundAccount).mockReturnValueOnce(new Promise((r) => { responder = r }))
      vi.mocked(registerRefund).mockResolvedValue(detalle())
      await abrir(detalle({ status: 'POR_REEMBOLSAR', status_display: 'Por reembolsar' }))
      expect(screen.getByText(/Reembolsar \$\s?112\.000 al comprador/)).toBeInTheDocument()
      const pedir = screen.getByRole('button', { name: 'Pedirle la cuenta al comprador' })
      fireEvent.click(pedir)
      fireEvent.click(pedir)
      expect(await screen.findByRole('button', { name: 'Pidiendo…' })).toBeDisabled()
      expect(requestRefundAccount).toHaveBeenCalledTimes(1)
      await act(async () => responder(detalle()))
      await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Le pedimos la cuenta al comprador.'))
      const registro = screen.getByRole('form', { name: 'Registrar el reembolso' })
      fireEvent.click(within(registro).getByRole('button', { name: 'Registrar el reembolso' }))
      expect(screen.getByText('Escribe la referencia del reembolso.')).toBeInTheDocument()
      fireEvent.change(screen.getByLabelText('Referencia del reembolso'), { target: { value: ' w-1 ' } })
      fireEvent.click(within(registro).getByRole('button', { name: 'Registrar el reembolso' }))
      await waitFor(() => expect(registerRefund).toHaveBeenCalledWith('c1', { refund_method: 'WOMPI', refund_reference: 'w-1' }))
      expect(toast.success).toHaveBeenCalledWith('Registramos el reembolso y le avisamos al comprador.')
      // Por transferencia, sin la cuenta del comprador no se registra
      fireEvent.change(screen.getByLabelText('Cómo se reembolsó'), { target: { value: 'TRANSFERENCIA' } })
      expect(screen.getByText('El comprador todavía no escribe la cuenta.')).toBeInTheDocument()
      expect(within(registro).getByRole('button', { name: 'Registrar el reembolso' })).toBeDisabled()
    })

    it('después de pedirle la cuenta, el medio pasa a transferencia y espera la cuenta', async () => {
      const pedida = detalle({ status: 'POR_REEMBOLSAR', refund_method: 'TRANSFERENCIA' })
      vi.mocked(requestRefundAccount).mockResolvedValue(pedida)
      await abrir(detalle({ status: 'POR_REEMBOLSAR', status_display: 'Por reembolsar' }))
      expect(screen.getByLabelText('Cómo se reembolsó')).toHaveValue('WOMPI')
      vi.mocked(getAdminClaim).mockResolvedValue(pedida)
      fireEvent.click(screen.getByRole('button', { name: 'Pedirle la cuenta al comprador' }))
      expect(await screen.findByText('El comprador todavía no escribe la cuenta.')).toBeInTheDocument()
      expect(screen.getByLabelText('Cómo se reembolsó')).toHaveValue('TRANSFERENCIA')
      expect(screen.getByRole('button', { name: 'Registrar el reembolso' })).toBeDisabled()
      expect(screen.queryByRole('button', { name: 'Pedirle la cuenta al comprador' })).not.toBeInTheDocument()
    })

    it('por transferencia espera la cuenta; con ella la muestra completa', async () => {
      await abrir(detalle({ status: 'POR_REEMBOLSAR', refund_method: 'TRANSFERENCIA' }))
      expect(screen.queryByRole('button', { name: 'Pedirle la cuenta al comprador' })).not.toBeInTheDocument()
      expect(screen.getByText('El comprador todavía no escribe la cuenta.')).toBeInTheDocument()
      expect(screen.getByRole('button', { name: 'Registrar el reembolso' })).toBeDisabled()
    })

    it('la cuenta del banco o de Nequi, y la de un reembolso hecho sin documento', async () => {
      await abrir(detalle({ status: 'POR_REEMBOLSAR', refund_method: 'TRANSFERENCIA', refund_account: CUENTA }))
      expect(screen.getByText(/Carmen Rosero · C\.C\. 1085123456 · Bancolombia · Ahorros 12345678901/)).toBeInTheDocument()
      expect(screen.getByRole('button', { name: 'Registrar el reembolso' })).toBeEnabled()
    })

    it('Nequi corriente y reembolsado', async () => {
      await abrir(detalle({
        status: 'REEMBOLSADO', refund_method: 'TRANSFERENCIA', refund_reference: 't-1', decision_note: 'Rota.',
        refund_account: { ...CUENTA, method: 'NEQUI', nequi_phone: '4567', document_number: '' },
      }))
      expect(screen.getByText(/Carmen Rosero · Nequi 4567/)).toBeInTheDocument()
      expect(screen.getByText('Reembolsado por transferencia · referencia t-1')).toBeInTheDocument()
      expect(screen.getByText(/Rota\./)).toBeInTheDocument()
      expect(screen.queryByRole('form')).not.toBeInTheDocument()
    })

    it('cuenta corriente y reembolsado por Wompi', async () => {
      await abrir(detalle({ status: 'REEMBOLSADO', refund_method: 'WOMPI', refund_reference: 'w-2', refund_account: { ...CUENTA, account_type: 'CORRIENTE' } }))
      expect(screen.getByText(/Bancolombia · Corriente 12345678901/)).toBeInTheDocument()
      expect(screen.getByText('Reembolsado por Wompi · referencia w-2')).toBeInTheDocument()
    })
  })
})
