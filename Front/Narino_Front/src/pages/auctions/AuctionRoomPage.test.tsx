import { describe, it, expect, vi, beforeEach } from 'vitest'
import { act, fireEvent, render, screen, waitFor } from '@testing-library/react'
import { QueryClient, QueryClientProvider } from '@tanstack/react-query'
import { MemoryRouter, Route, Routes, useLocation } from 'react-router-dom'
import { AxiosError, type AxiosResponse } from 'axios'
import { toast } from 'sonner'

import { deleteAuction, getAuctionBids, getAuctionById, placeBid } from '@/api/auctions.api'
import AuctionRoomPage from '@/pages/auctions/AuctionRoomPage'
import { useAuctionSocket, type AuctionSocketCallback } from '@/services/auctionSocket'
import { useAuthStore } from '@/store/authStore'
import { renderWithProviders } from '@/test/render'
import type { Auction, AuctionStatus, BidHistoryItem, User } from '@/types'
import { getButton, getLink } from '@/test/queries'

vi.mock('@/api/auctions.api', () => ({
  getAuctionById: vi.fn(),
  placeBid: vi.fn(),
  getAuctionBids: vi.fn(),
  deleteAuction: vi.fn(),
}))
vi.mock('@/services/auctionSocket', () => ({ useAuctionSocket: vi.fn() }))
vi.mock('sonner', () => ({ toast: { error: vi.fn(), success: vi.fn(), info: vi.fn() } }))

const mockedGet = vi.mocked(getAuctionById)
const mockedBid = vi.mocked(placeBid)
const mockedSocket = vi.mocked(useAuctionSocket)
const mockedBids = vi.mocked(getAuctionBids)
const mockedDelete = vi.mocked(deleteAuction)

const SELLER = { id: 's', email: 'v@x.co', first_name: 'Vera', last_name: 'Paz', role: 'artist', is_verified: true } as User

function bid(n: number, extra: Partial<BidHistoryItem> = {}): BidHistoryItem {
  return {
    id: `b${n}`,
    amount: String(200000 + n * 1000),
    bidder_name: `Persona ${n}`,
    is_mine: false,
    created_at: '2026-01-02T15:04:05Z',
    ...extra,
  }
}

function makeAuction(status: AuctionStatus = 'ACTIVA'): Auction {
  return {
    id: '9',
    artwork: 'a',
    seller: 's',
    base_price: '100000',
    current_price: '200000',
    highest_bidder: null,
    status,
    starts_at: '2026-01-01T10:00:00Z',
    ends_at: new Date(Date.now() + 2 * 24 * 3600 * 1000).toISOString(),
    winner: null,
    created_at: '',
    updated_at: '',
  }
}

let emit: AuctionSocketCallback

function renderRoom() {
  return renderWithProviders(<AuctionRoomPage />, { route: '/auctions/9', path: '/auctions/:id' })
}

describe('AuctionRoomPage', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    useAuthStore.setState({ isAuthenticated: true, user: null })
    mockedGet.mockResolvedValue(makeAuction())
    mockedBids.mockResolvedValue([])
    mockedSocket.mockImplementation((_id, cb) => {
      emit = cb
      return { current: null }
    })
  })

  it('muestra cargando, y luego la puja actual, el precio base, el tiempo restante y los detalles', async () => {
    renderRoom()
    expect(screen.getByText('Entrando a la sala de subasta…')).toBeInTheDocument()
    expect(await screen.findByText(/200\.000/)).toBeInTheDocument()
    expect(screen.getByText(/Precio base:/)).toHaveTextContent('100.000')
    expect(screen.getByText('En curso')).toBeInTheDocument()
    expect(screen.getByText('Tiempo restante')).toBeInTheDocument()
    expect(screen.getByText('Puja mínima: $200.001')).toBeInTheDocument()
    expect(mockedGet).toHaveBeenCalledWith('9')
    expect(mockedSocket).toHaveBeenLastCalledWith('9', expect.any(Function), true)
  })

  it('muestra qué obra se subasta: título, artista, foto y enlace a la obra', async () => {
    mockedGet.mockResolvedValue({
      ...makeAuction(),
      artwork_title: 'Carroza del Sol',
      artist_name: 'Vera Paz',
      artwork_image_url: 'https://img.test/carroza.jpg',
    })
    renderRoom()
    expect(await screen.findByRole('heading', { level: 1, name: 'Carroza del Sol' })).toBeInTheDocument()
    expect(screen.getByText('de Vera Paz')).toBeInTheDocument()
    expect(screen.getByRole('img', { name: 'Carroza del Sol' })).toHaveAttribute('src', 'https://img.test/carroza.jpg')
    expect(screen.getByRole('link', { name: 'Ver la obra' })).toHaveAttribute('href', '/artworks/a')
  })

  it('sin datos de la obra: «Obra sin título», un recuadro en vez de foto y sin artista', async () => {
    renderRoom()
    expect(await screen.findByRole('heading', { level: 1, name: 'Obra sin título' })).toBeInTheDocument()
    expect(screen.getByRole('img', { name: 'Obra en subasta' }).tagName).toBe('DIV')
    expect(screen.queryByText(/^de /)).not.toBeInTheDocument()
  })

  it('subasta inexistente: muestra el error y vuelve a subastas', async () => {
    mockedGet.mockRejectedValue(new Error('404'))
    renderRoom()
    expect(await screen.findByText('No se encontró esta subasta.')).toBeInTheDocument()
    expect(getLink('← Volver a subastas')).toHaveAttribute('href', '/auctions')
  })

  it('subasta cerrada: sin formulario ni tiempo restante, y no abre el socket', async () => {
    mockedGet.mockResolvedValue(makeAuction('CERRADA'))
    renderRoom()
    expect(await screen.findByText('Finalizada')).toBeInTheDocument()
    expect(screen.queryByText('Hacer una puja')).not.toBeInTheDocument()
    expect(screen.queryByText('Tiempo restante')).not.toBeInTheDocument()
    expect(mockedSocket).toHaveBeenLastCalledWith('9', expect.any(Function), false)
  })

  it('subasta cancelada se etiqueta como cancelada', async () => {
    mockedGet.mockResolvedValue(makeAuction('CANCELADA'))
    renderRoom()
    expect(await screen.findByText('Cancelada')).toBeInTheDocument()
  })

  it('sin sesión pide iniciar sesión para pujar', async () => {
    useAuthStore.setState({ isAuthenticated: false })
    renderRoom()
    expect(await screen.findByText('Debes iniciar sesión para hacer una puja.')).toBeInTheDocument()
    expect(getLink('Iniciar sesión')).toHaveAttribute('href', '/login')
    expect(screen.queryByText('Hacer una puja')).not.toBeInTheDocument()
  })

  it('«Iniciar sesión» lleva al login recordando la sala, para volver a ella al entrar', async () => {
    useAuthStore.setState({ isAuthenticated: false })
    function Login() {
      const { state } = useLocation()
      return <p>login-desde:{(state as { from: string }).from}</p>
    }
    render(
      <QueryClientProvider client={new QueryClient({ defaultOptions: { queries: { retry: false } } })}>
        <MemoryRouter initialEntries={['/auctions/9']}>
          <Routes>
            <Route path="/auctions/:id" element={<AuctionRoomPage />} />
            <Route path="/login" element={<Login />} />
          </Routes>
        </MemoryRouter>
      </QueryClientProvider>,
    )
    fireEvent.click(await screen.findByRole('link', { name: 'Iniciar sesión' }))
    expect(await screen.findByText('login-desde:/auctions/9')).toBeInTheDocument()
  })

  it('el botón Pujar se habilita solo con un monto mayor al actual y registra la puja', async () => {
    mockedBid.mockResolvedValue({ detail: 'ok', bid_id: 'b' })
    const { queryClient } = renderRoom()
    // La lista de subastas ya estaba en caché, con el precio de antes
    queryClient.setQueryData(['auctions', 'ACTIVA'], [])
    const input = await screen.findByRole('spinbutton')
    const button = getButton(/Pujar/)
    expect(button).toBeDisabled()
    fireEvent.change(input, { target: { value: '150000' } })
    expect(button).toBeDisabled()
    fireEvent.change(input, { target: { value: '250000' } })
    expect(button).toBeEnabled()
    fireEvent.click(button)
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Puja registrada exitosamente'))
    expect(mockedBid).toHaveBeenCalledWith('9', 250000)
    expect(input).toHaveValue(null)
    // V-0032: el precio de la sala se vuelve a pedir (sin depender del socket) y la lista queda por recargar
    await waitFor(() => expect(mockedGet).toHaveBeenCalledTimes(2))
    expect(queryClient.getQueryState(['auctions', 'ACTIVA'])?.isInvalidated).toBe(true)
  })

  it('HU-27: con incremento, la puja mínima sube el porcentaje y se recalcula con cada puja en vivo', async () => {
    mockedGet.mockResolvedValue({ ...makeAuction(), min_increment_pct: '5' })
    renderRoom()
    expect(
      await screen.findByText('Puja mínima: $210.000 (cada puja sube al menos 5 % sobre el precio actual)'),
    ).toBeInTheDocument()
    const input = screen.getByRole('spinbutton')
    expect(input).toHaveAttribute('min', '210000')
    fireEvent.change(input, { target: { value: '209999' } })
    expect(getButton(/Pujar/)).toBeDisabled()
    fireEvent.change(input, { target: { value: '210000' } })
    expect(getButton(/Pujar/)).toBeEnabled()
    act(() =>
      emit({ type: 'bid_placed', current_price: '210000', highest_bidder_id: 'u', amount: '210000', bidder_name: 'Ana' }),
    )
    expect(screen.getByText('Puja mínima: $220.500 (cada puja sube al menos 5 % sobre el precio actual)')).toBeInTheDocument()
    expect(getButton(/Pujar/)).toBeDisabled()
  })

  it('MO-EXP-02: una puja de 10.000.000.000 no se envía y avisa con el texto de la app; 9.999.999.999 sí', async () => {
    mockedBid.mockResolvedValue({ detail: 'ok', bid_id: 'b' })
    renderRoom()
    const input = await screen.findByRole('spinbutton')
    expect(input).toHaveAttribute('max', '9999999999')
    fireEvent.change(input, { target: { value: '10000000000' } })
    fireEvent.click(getButton(/Pujar/))
    expect(toast.error).toHaveBeenCalledWith('Tu puja no puede pasar de $9.999.999.999')
    expect(mockedBid).not.toHaveBeenCalled()
    expect(input).toHaveValue(10000000000)

    fireEvent.change(input, { target: { value: '9999999999' } })
    fireEvent.click(getButton(/Pujar/))
    await waitFor(() => expect(mockedBid).toHaveBeenCalledOnce())
    expect(mockedBid).toHaveBeenCalledWith('9', 9_999_999_999)
  })

  it('si la puja falla avisa y conserva el monto', async () => {
    mockedBid.mockRejectedValue(new Error('x'))
    renderRoom()
    const input = await screen.findByRole('spinbutton')
    fireEvent.change(input, { target: { value: '300000' } })
    fireEvent.click(getButton(/Pujar/))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('No se pudo registrar la puja. Verifica el monto.'))
    expect(input).toHaveValue(300000)
  })

  describe('#508: regla de pago y pujas bloqueadas', () => {
    const REGLA = 'Si ganas, tienes 48 horas para pagar. Si no pagas dos subastas ganadas, se bloquean tus pujas.'
    const BLOQUEADAS =
      'No puedes pujar: tienes dos subastas ganadas sin pagar. Escribe al equipo de Nariño Cultura para habilitarte.'

    function rechazo(status: number, data?: unknown) {
      return new AxiosError('x', 'ERR', undefined, undefined, { status, data } as AxiosResponse)
    }

    it('la regla de pago se lee junto al formulario y en la invitación a iniciar sesión', async () => {
      renderRoom()
      expect(await screen.findByText(REGLA)).toBeInTheDocument()
      expect(screen.queryByRole('alert')).not.toBeInTheDocument()

      useAuthStore.setState({ isAuthenticated: false })
      expect(await screen.findByText('Debes iniciar sesión para hacer una puja.')).toBeInTheDocument()
      expect(screen.getByText(REGLA)).toBeInTheDocument()
    })

    it('con las pujas ya bloqueadas al entrar, avisa y no deja escribir ni pujar', async () => {
      useAuthStore.setState({ isAuthenticated: true, user: { ...SELLER, id: 'u', bids_blocked: true } })
      renderRoom()
      expect(await screen.findByRole('alert')).toHaveTextContent(BLOQUEADAS)
      expect(screen.getByRole('spinbutton')).toBeDisabled()
      expect(getButton(/Pujar/)).toBeDisabled()
    })

    it('si el servidor responde que están bloqueadas, avisa y bloquea el formulario', async () => {
      mockedBid.mockRejectedValue(rechazo(403, { detail: BLOQUEADAS, code: 'bids_blocked' }))
      renderRoom()
      const input = await screen.findByRole('spinbutton')
      fireEvent.change(input, { target: { value: '300000' } })
      fireEvent.click(getButton(/Pujar/))

      expect(await screen.findByRole('alert')).toHaveTextContent(BLOQUEADAS)
      expect(toast.error).toHaveBeenCalledWith(BLOQUEADAS)
      expect(input).toBeDisabled()
      expect(getButton(/Pujar/)).toBeDisabled()
    })

    it.each([
      ['otro 403', rechazo(403, { detail: 'No permitido.' })],
      ['un 403 sin cuerpo', rechazo(403)],
      ['un 400', rechazo(400, { code: 'bids_blocked' })],
    ])('%s no bloquea: es el aviso de siempre', async (_caso, error) => {
      mockedBid.mockRejectedValue(error)
      renderRoom()
      const input = await screen.findByRole('spinbutton')
      fireEvent.change(input, { target: { value: '300000' } })
      fireEvent.click(getButton(/Pujar/))

      await waitFor(() => expect(toast.error).toHaveBeenCalledWith('No se pudo registrar la puja. Verifica el monto.'))
      expect(screen.queryByRole('alert')).not.toBeInTheDocument()
      expect(input).not.toBeDisabled()
    })
  })

  it('eventos en tiempo real: conectado, snapshot, puja nueva (recarga el historial del servidor) y cierre', async () => {
    const { queryClient } = renderRoom()
    queryClient.setQueryData(['auctions', 'ACTIVA'], [])
    await screen.findByText(/200\.000/)
    expect(screen.queryByText('En tiempo real')).not.toBeInTheDocument()
    expect(mockedBids).toHaveBeenCalledTimes(1)

    act(() => emit({ type: 'connected', auction_id: '9' }))
    expect(screen.getByText('En tiempo real')).toBeInTheDocument()

    act(() => emit({ type: 'snapshot', current_price: '220000', highest_bidder_id: null, status: 'ACTIVA', ends_at: '' }))
    expect(screen.getByText(/220\.000/, { selector: 'p.font-display' })).toBeInTheDocument()

    mockedBids.mockResolvedValue([bid(41, { bidder_name: 'Ana' })])
    act(() =>
      emit({ type: 'bid_placed', current_price: '241000', highest_bidder_id: 'u', amount: '241000', bidder_name: 'Ana' }),
    )
    expect(toast.success).toHaveBeenCalledWith(expect.stringContaining('Nueva puja'))
    // La lista de subastas muestra el precio: queda por recargar (V-0032)
    expect(queryClient.getQueryState(['auctions', 'ACTIVA'])?.isInvalidated).toBe(true)
    expect(screen.getByText('Puja mínima: $241.001')).toBeInTheDocument()
    expect(await screen.findByText('Ana')).toBeInTheDocument()
    expect(mockedBids).toHaveBeenCalledTimes(2)
    expect(screen.getByText('Pujas recientes')).toBeInTheDocument()

    act(() => emit({ type: 'auction_closed', winner_id: null }))
    expect(toast.info).toHaveBeenCalledWith('La subasta ha finalizado.')

    act(() => emit({ type: 'error', message: 'x' }))
  })

  it('historial de pujas del servidor: la más reciente primero, máximo 20, "Tú" en las mías', async () => {
    mockedBids.mockResolvedValue([bid(30, { is_mine: true }), ...Array.from({ length: 20 }, (_, i) => bid(29 - i))])
    renderRoom()
    expect(await screen.findByText('Tú')).toBeInTheDocument()
    const rows = screen.getByText('Pujas recientes').nextElementSibling!.children
    expect(rows).toHaveLength(20)
    expect(rows[0]).toHaveTextContent(/230\.000/)
    expect(rows[0]).toHaveClass('text-oro')
    expect(screen.getByText('Persona 11')).toBeInTheDocument()
    expect(screen.queryByText('Persona 10')).not.toBeInTheDocument()
    expect(mockedBids).toHaveBeenCalledWith('9')
  })

  it('si el historial de pujas no carga, la sala sigue funcionando sin la lista', async () => {
    mockedBids.mockRejectedValue(new Error('500'))
    renderRoom()
    expect(await screen.findByText('Hacer una puja')).toBeInTheDocument()
    await waitFor(() => expect(mockedBids).toHaveBeenCalled())
    expect(screen.queryByText('Pujas recientes')).not.toBeInTheDocument()
  })

  it('una subasta cerrada también muestra su historial de pujas', async () => {
    mockedGet.mockResolvedValue(makeAuction('CERRADA'))
    mockedBids.mockResolvedValue([bid(1)])
    renderRoom()
    expect(await screen.findByText('Persona 1')).toBeInTheDocument()
  })

  it('al registrar mi puja recarga el historial', async () => {
    mockedBid.mockResolvedValue({ detail: 'ok', bid_id: 'b' })
    renderRoom()
    fireEvent.change(await screen.findByRole('spinbutton'), { target: { value: '250000' } })
    fireEvent.click(getButton(/Pujar/))
    await waitFor(() => expect(mockedBids).toHaveBeenCalledTimes(2))
  })

  describe('avisos según la fase', () => {
    it('en revisión y no es mía: aviso sin acciones ni formulario', async () => {
      mockedGet.mockResolvedValue(makeAuction('PENDIENTE'))
      renderRoom()
      expect(await screen.findByText('Esta subasta aún no ha sido aprobada.')).toBeInTheDocument()
      expect(screen.getByText('En revisión')).toBeInTheDocument()
      expect(screen.queryByText('Cancelar subasta')).not.toBeInTheDocument()
      expect(screen.queryByText('Hacer una puja')).not.toBeInTheDocument()
    })

    it('cancelada: aviso', async () => {
      mockedGet.mockResolvedValue(makeAuction('CANCELADA'))
      renderRoom()
      expect(await screen.findByText('Esta subasta fue cancelada.')).toBeInTheDocument()
    })

    it('aprobada pero todavía no empieza: dice cuándo se abren las pujas y no deja pujar', async () => {
      mockedGet.mockResolvedValue({ ...makeAuction(), starts_at: new Date(2030, 4, 10, 18, 30).toISOString() })
      renderRoom()
      expect(await screen.findByText(/Las pujas se abren el 10 de mayo a las 18:30\./)).toBeInTheDocument()
      expect(screen.queryByText('Hacer una puja')).not.toBeInTheDocument()
      expect(screen.queryByText('Debes iniciar sesión para hacer una puja.')).not.toBeInTheDocument()
    })

    it('en curso y es mía: puedo seguir las pujas pero no pujar', async () => {
      useAuthStore.setState({ user: SELLER })
      renderRoom()
      expect(await screen.findByText('Es tu subasta: puedes seguir las pujas en vivo, pero no pujar.')).toBeInTheDocument()
      expect(screen.queryByText('Hacer una puja')).not.toBeInTheDocument()
    })
  })

  describe('el vendedor de una subasta en revisión', () => {
    beforeEach(() => {
      useAuthStore.setState({ user: SELLER })
      mockedGet.mockResolvedValue(makeAuction('PENDIENTE'))
    })

    it('ve el aviso, el enlace para editar y el botón para cancelar', async () => {
      renderRoom()
      expect(
        await screen.findByText('Tu subasta está en revisión. Un administrador la aprobará antes de que salga en vivo.'),
      ).toBeInTheDocument()
      expect(getLink('Editar')).toHaveAttribute('href', '/auctions/9/edit')
      expect(getButton('Cancelar subasta')).toBeEnabled()
    })

    it('"Mantenerla" cierra la confirmación sin borrar nada', async () => {
      renderRoom()
      fireEvent.click(await screen.findByText('Cancelar subasta'))
      const dialog = screen.getByRole('alertdialog')
      expect(dialog).toHaveTextContent('¿Cancelar esta subasta?')
      expect(dialog).toHaveTextContent(
        'Se borra de la lista y tu obra sigue disponible. Después puedes abrir otra subasta cuando quieras.',
      )
      fireEvent.click(getButton('Mantenerla'))
      expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument()
      expect(mockedDelete).not.toHaveBeenCalled()
    })

    it('"Sí, cancelar" borra la subasta, avisa y vuelve a la lista', async () => {
      mockedDelete.mockResolvedValue(undefined)
      renderRoom()
      fireEvent.click(await screen.findByText('Cancelar subasta'))
      fireEvent.click(getButton('Sí, cancelar'))
      await waitFor(() => expect(screen.getByTestId('location').textContent).toBe('/auctions'))
      expect(mockedDelete).toHaveBeenCalledWith('9')
      expect(toast.success).toHaveBeenCalledWith('Subasta cancelada.')
    })

    it('si el servidor no deja cancelarla, muestra su mensaje y cierra la confirmación', async () => {
      mockedDelete.mockRejectedValue(
        new AxiosError('400', '400', undefined, undefined, {
          status: 400,
          data: { detail: 'Solo se pueden modificar o eliminar subastas en estado PENDIENTE.' },
        } as AxiosResponse),
      )
      renderRoom()
      fireEvent.click(await screen.findByText('Cancelar subasta'))
      fireEvent.click(getButton('Sí, cancelar'))
      await waitFor(() =>
        expect(toast.error).toHaveBeenCalledWith('Solo se pueden modificar o eliminar subastas en estado PENDIENTE.'),
      )
      expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument()
    })
  })
})
