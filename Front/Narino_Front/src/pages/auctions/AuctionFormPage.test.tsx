import { beforeEach, describe, expect, it, vi } from 'vitest'
import { fireEvent, screen, waitFor } from '@testing-library/react'
import { AxiosError, type AxiosResponse } from 'axios'
import { toast } from 'sonner'

import { getMyArtistProfile } from '@/api/artists.api'
import { getArtworks } from '@/api/artworks.api'
import { createAuction, getAuctionById, updateAuction } from '@/api/auctions.api'
import AuctionFormPage from '@/pages/auctions/AuctionFormPage'
import { useAuthStore } from '@/store/authStore'
import { renderWithProviders } from '@/test/render'
import { getButton, getLink } from '@/test/queries'
import type { ArtistProfile, Artwork, Auction, User } from '@/types'
import { toLocalInput } from '@/utils/auctionSchedule'

vi.mock('@/api/artists.api', () => ({ getMyArtistProfile: vi.fn() }))
vi.mock('@/api/artworks.api', () => ({ getArtworks: vi.fn() }))
vi.mock('@/api/auctions.api', () => ({ createAuction: vi.fn(), getAuctionById: vi.fn(), updateAuction: vi.fn() }))
vi.mock('sonner', () => ({ toast: { success: vi.fn(), info: vi.fn(), error: vi.fn() } }))

const mockedProfile = vi.mocked(getMyArtistProfile)
const mockedArtworks = vi.mocked(getArtworks)
const mockedCreate = vi.mocked(createAuction)
const mockedGet = vi.mocked(getAuctionById)
const mockedUpdate = vi.mocked(updateAuction)

const HOUR = 3_600_000
const ME = { id: 'u1', email: 'a@x.co', first_name: 'Ana', last_name: 'Ruiz', role: 'artist', is_verified: true } as User

function artwork(id: string, title: string, status: Artwork['status'] = 'DISPONIBLE'): Artwork {
  return { id, title, status } as Artwork
}

/** Subasta PENDIENTE de la persona: empieza en 2030 y dura 36 h. */
function pending(extra: Partial<Auction> = {}): Auction {
  const startsAt = new Date(2030, 2, 10, 9, 0)
  return {
    id: 'a9',
    artwork: 'o1',
    artwork_title: 'Volcán Galeras',
    seller: 'u1',
    base_price: '300000.00',
    current_price: '300000.00',
    highest_bidder: null,
    status: 'PENDIENTE',
    starts_at: startsAt.toISOString(),
    ends_at: new Date(startsAt.getTime() + 36 * HOUR).toISOString(),
    winner: null,
    created_at: '',
    updated_at: '',
    ...extra,
  }
}

function serverError(data: unknown) {
  return new AxiosError('400', '400', undefined, undefined, { status: 400, data } as AxiosResponse)
}

const renderNew = () => renderWithProviders(<AuctionFormPage />, { route: '/auctions/new', path: '/auctions/new' })
const renderEdit = () => renderWithProviders(<AuctionFormPage />, { route: '/auctions/a9/edit', path: '/auctions/:id/edit' })

beforeEach(() => {
  vi.clearAllMocks()
  useAuthStore.setState({ user: ME, isAuthenticated: true })
})

describe('AuctionFormPage: abrir subasta', () => {
  beforeEach(() => {
    mockedProfile.mockResolvedValue({ slug: 'ana-ruiz' } as ArtistProfile)
    mockedArtworks.mockResolvedValue({
      count: 3,
      next: null,
      previous: null,
      results: [artwork('o1', 'Volcán Galeras'), artwork('o2', 'Ya vendida', 'VENDIDA'), artwork('o3', 'Laguna de la Cocha')],
    })
  })

  it('solo ofrece las obras disponibles de la persona, con duración de 7 días por defecto', async () => {
    renderNew()
    expect(screen.getByText('Cargando…')).toBeInTheDocument()
    expect(await screen.findByText('Abrir subasta')).toBeInTheDocument()
    expect(screen.getByRole('option', { name: 'Volcán Galeras' })).toBeInTheDocument()
    expect(screen.getByRole('option', { name: 'Laguna de la Cocha' })).toBeInTheDocument()
    expect(screen.queryByRole('option', { name: 'Ya vendida' })).not.toBeInTheDocument()
    expect(mockedArtworks).toHaveBeenCalledWith({ artist: 'ana-ruiz', status: 'DISPONIBLE', page_size: 100 })
    expect(getButton('7 días')).toHaveAttribute('aria-pressed', 'true')
    expect(screen.getByText('Un administrador revisa cada subasta antes de publicarla. Te avisaremos cuando salga en vivo.')).toBeInTheDocument()
  })

  it('envía la subasta con fechas en UTC, avisa y abre su sala', async () => {
    mockedCreate.mockResolvedValue(pending({ id: 'n1' }))
    renderNew()
    fireEvent.change(await screen.findByLabelText('Obra'), { target: { value: 'o3' } })
    fireEvent.change(screen.getByLabelText('Precio base'), { target: { value: '450000' } })
    fireEvent.change(screen.getByLabelText('Empieza'), { target: { value: '2030-06-01T10:00' } })
    fireEvent.click(getButton('3 días'))
    fireEvent.click(getButton('Enviar a revisión'))
    await waitFor(() => expect(screen.getByTestId('location').textContent).toBe('/auctions/n1'))
    expect(mockedCreate).toHaveBeenCalledWith({
      artwork: 'o3',
      base_price: '450000',
      starts_at: new Date(2030, 5, 1, 10, 0).toISOString(),
      ends_at: new Date(2030, 5, 4, 10, 0).toISOString(),
    })
    expect(toast.success).toHaveBeenCalledWith('Subasta enviada. Saldrá en vivo cuando un administrador la apruebe.')
  })

  it('muestra el error del servidor y deja volver a intentar', async () => {
    mockedCreate.mockRejectedValue(serverError({ detail: 'La obra debe estar DISPONIBLE para iniciar una subasta.' }))
    renderNew()
    fireEvent.change(await screen.findByLabelText('Obra'), { target: { value: 'o1' } })
    fireEvent.change(screen.getByLabelText('Precio base'), { target: { value: '450000' } })
    fireEvent.click(getButton('Enviar a revisión'))
    expect(await screen.findByRole('alert')).toHaveTextContent('La obra debe estar DISPONIBLE para iniciar una subasta.')
    expect(getButton('Enviar a revisión')).toBeEnabled()
  })

  it('si al artista le faltan datos para vender, lo explica con el enlace en vez del error suelto (V-0037)', async () => {
    mockedCreate.mockRejectedValue(
      serverError({ detail: 'Para vender, primero completa tus datos de pago en tu perfil.', missing: ['payout_account'] }),
    )
    renderNew()
    fireEvent.change(await screen.findByLabelText('Obra'), { target: { value: 'o1' } })
    fireEvent.change(screen.getByLabelText('Precio base'), { target: { value: '450000' } })
    fireEvent.click(getButton('Enviar a revisión'))
    expect(await screen.findByRole('alert')).toHaveTextContent('Para vender, primero completa tus datos de pago en tu perfil.')
    expect(screen.getAllByRole('alert')).toHaveLength(1)
    expect(screen.getByRole('link', { name: 'Completa tus datos para vender' })).toHaveAttribute('href', '/dashboard/profile#datos-de-pago')
  })

  it('sin obras disponibles lleva a publicar una', async () => {
    mockedArtworks.mockResolvedValue({ count: 1, next: null, previous: null, results: [artwork('o2', 'Ya vendida', 'VENDIDA')] })
    renderNew()
    expect(await screen.findByText('No tienes obras disponibles para subastar. Publica una primero desde "Mis obras".')).toBeInTheDocument()
    expect(getLink('Publicar una obra')).toHaveAttribute('href', '/dashboard/artworks/new')
  })

  it('sin perfil de artista lleva a crearlo y no pide obras', async () => {
    mockedProfile.mockResolvedValue(null)
    renderNew()
    expect(await screen.findByText('Para abrir una subasta primero crea tu perfil de artista.')).toBeInTheDocument()
    expect(getLink('Crear mi perfil')).toHaveAttribute('href', '/dashboard')
    expect(mockedArtworks).not.toHaveBeenCalled()
  })

  it('un perfil sin slug no pide obras y dice que no hay disponibles', async () => {
    mockedProfile.mockResolvedValue({ slug: '' } as ArtistProfile)
    renderNew()
    expect(await screen.findByText('No tienes obras disponibles para subastar. Publica una primero desde "Mis obras".')).toBeInTheDocument()
    expect(mockedArtworks).not.toHaveBeenCalled()
  })

  it('si no se pueden cargar las obras lo dice', async () => {
    mockedArtworks.mockRejectedValue(new Error('500'))
    renderNew()
    expect(await screen.findByText('No pudimos cargar tus obras.')).toBeInTheDocument()
    expect(getLink('← Volver a subastas')).toHaveAttribute('href', '/auctions')
  })
})

describe('AuctionFormPage: editar una subasta en revisión', () => {
  it('muestra la obra fija, el precio y la duración exacta, sin duración elegida', async () => {
    mockedGet.mockResolvedValue(pending())
    renderEdit()
    expect(await screen.findByText('Editar subasta')).toBeInTheDocument()
    expect(mockedGet).toHaveBeenCalledWith('a9')
    expect(screen.getByText('Volcán Galeras')).toBeInTheDocument()
    expect(screen.getByText('La obra de una subasta no se puede cambiar.')).toBeInTheDocument()
    expect(screen.getByLabelText('Precio base')).toHaveValue(300000)
    expect(screen.getByLabelText('Empieza')).toHaveValue(toLocalInput(new Date(2030, 2, 10, 9, 0)))
    expect(screen.getByText('Duración actual: 36 h')).toBeInTheDocument()
    for (const d of ['1 día', '3 días', '7 días', '14 días', '30 días']) {
      expect(getButton(d)).toHaveAttribute('aria-pressed', 'false')
    }
    expect(screen.queryByText(/Un administrador revisa cada subasta/)).not.toBeInTheDocument()
  })

  it('cambiar solo el precio manda solo base_price y vuelve a la sala', async () => {
    mockedGet.mockResolvedValue(pending())
    mockedUpdate.mockResolvedValue(pending({ base_price: '350000.00' }))
    renderEdit()
    fireEvent.change(await screen.findByLabelText('Precio base'), { target: { value: '350000' } })
    fireEvent.click(getButton('Guardar cambios'))
    await waitFor(() => expect(screen.getByTestId('location').textContent).toBe('/auctions/a9'))
    expect(mockedUpdate).toHaveBeenCalledWith('a9', { base_price: '350000' })
    expect(toast.success).toHaveBeenCalledWith('Guardamos los cambios de tu subasta.')
  })

  it('cambiar la duración manda solo el fin, contado desde el inicio guardado', async () => {
    mockedGet.mockResolvedValue(pending())
    mockedUpdate.mockResolvedValue(pending())
    renderEdit()
    fireEvent.click(await screen.findByText('1 día'))
    expect(screen.queryByText('Duración actual: 36 h')).not.toBeInTheDocument()
    fireEvent.click(getButton('Guardar cambios'))
    await waitFor(() => expect(mockedUpdate).toHaveBeenCalled())
    expect(mockedUpdate).toHaveBeenCalledWith('a9', { ends_at: new Date(2030, 2, 11, 9, 0).toISOString() })
  })

  it('sin cambios no llama al servidor', async () => {
    mockedGet.mockResolvedValue(pending())
    renderEdit()
    fireEvent.click(await screen.findByText('Guardar cambios'))
    expect(toast.info).toHaveBeenCalledWith('No cambiaste nada.')
    expect(mockedUpdate).not.toHaveBeenCalled()
  })

  it('muestra el mensaje del servidor si rechaza la edición', async () => {
    mockedGet.mockResolvedValue(pending())
    mockedUpdate.mockRejectedValue(serverError({ detail: 'Solo se pueden modificar o eliminar subastas en estado PENDIENTE.' }))
    renderEdit()
    fireEvent.change(await screen.findByLabelText('Precio base'), { target: { value: '350000' } })
    fireEvent.click(getButton('Guardar cambios'))
    expect(await screen.findByRole('alert')).toHaveTextContent('Solo se pueden modificar o eliminar subastas en estado PENDIENTE.')
  })

  it('una subasta ajena o ya aprobada no se edita', async () => {
    mockedGet.mockResolvedValue(pending({ status: 'ACTIVA' }))
    const { unmount } = renderEdit()
    expect(await screen.findByText('Solo puedes editar tus subastas mientras están en revisión.')).toBeInTheDocument()
    expect(getLink('Ver la subasta')).toHaveAttribute('href', '/auctions/a9')
    unmount()
    mockedGet.mockResolvedValue(pending({ seller: 'otra' }))
    renderEdit()
    expect(await screen.findByText('Solo puedes editar tus subastas mientras están en revisión.')).toBeInTheDocument()
    expect(screen.queryByText('Guardar cambios')).not.toBeInTheDocument()
  })

  it('una subasta que no existe lo dice', async () => {
    mockedGet.mockRejectedValue(new Error('404'))
    renderEdit()
    expect(await screen.findByText('No se encontró esta subasta.')).toBeInTheDocument()
    expect(mockedProfile).not.toHaveBeenCalled()
  })
})
