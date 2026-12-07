import { describe, it, expect, vi, beforeEach } from 'vitest'
import { fireEvent, screen, waitFor, within } from '@testing-library/react'
import { toast } from 'sonner'

import { followArtist, getArtistBySlug } from '@/api/artists.api'
import { getArtworks } from '@/api/artworks.api'
import { getArtistPortfolio } from '@/api/portfolio.api'
import { getMusicianWorks } from '@/api/musicians.api'
import ArtistProfilePage from '@/pages/artist/ArtistProfilePage'
import { useAuthStore } from '@/store/authStore'
import { makeArtwork, makeObraMusical, paginated } from '@/test/fixtures'
import { renderWithProviders } from '@/test/render'
import type { ArtistProfile } from '@/types'
import { findButton, getButton, getLink } from '@/test/queries'

vi.mock('@/api/artists.api', () => ({ getArtistBySlug: vi.fn(), followArtist: vi.fn() }))
vi.mock('@/api/artworks.api', () => ({ getArtworks: vi.fn() }))
vi.mock('@/api/portfolio.api', () => ({ getArtistPortfolio: vi.fn() }))
vi.mock('@/api/musicians.api', () => ({ getMusicianWorks: vi.fn() }))
vi.mock('@/api/admin.api', () => ({ setArtistEndorsement: vi.fn() }))
vi.mock('sonner', () => ({ toast: { error: vi.fn(), success: vi.fn() } }))

const mockedArtist = vi.mocked(getArtistBySlug)
const mockedFollow = vi.mocked(followArtist)
const mockedArtworks = vi.mocked(getArtworks)
const mockedPortfolio = vi.mocked(getArtistPortfolio)

const ARTIST: ArtistProfile = {
  id: 'a1',
  user_id: 'u1',
  slug: 'ana-barniz',
  artistic_name: 'Ana Barniz',
  bio: 'Pintora de Pasto',
  trajectory: '20 años de oficio',
  discipline: 'Pintura',
  city: 'Pasto',
  // V-0035: el contacto sale de la cuenta, solo si lo publicó
  contact: {
    website_url: 'https://ana.test',
    instagram_url: 'https://instagram.com/ana',
    facebook_url: 'https://facebook.com/ana',
    tiktok_url: 'https://tiktok.com/@ana',
    youtube_url: '',
    phone: '',
  },
  profile_type: 'INDIVIDUAL', services: [], members: [], is_endorsed: false, endorsed_at: null,
  followers_count: 42,
  is_public: true,
  profile_image_url: 'https://img.test/ana.jpg',
  created_at: '',
  updated_at: '',
  is_following: false,
}

function renderPage() {
  return renderWithProviders(<ArtistProfilePage />, { route: '/artists/ana-barniz', path: '/artists/:slug' })
}

describe('ArtistProfilePage', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    useAuthStore.setState({ isAuthenticated: false, user: null })
    mockedArtist.mockResolvedValue(ARTIST)
    mockedArtworks.mockResolvedValue(paginated([makeArtwork()], { count: 5 }))
    mockedPortfolio.mockResolvedValue([])
  })

  it('muestra «Fotos y videos» cuando el artista subió alguno, y nada si no', async () => {
    mockedPortfolio.mockResolvedValue([
      { id: 'p1', kind: 'IMAGEN', title: 'Mural', description: 'En Pasto', position: 0, media_url: 'https://img.test/m.jpg', created_at: '', updated_at: '' },
      { id: 'p2', kind: 'VIDEO', title: 'Taller', description: '', position: 1, media_url: 'https://img.test/t.mp4', created_at: '', updated_at: '' },
    ])
    renderPage()
    expect(await screen.findByRole('heading', { name: 'Fotos y videos' })).toBeInTheDocument()
    expect(mockedPortfolio).toHaveBeenCalledWith('ana-barniz')
    expect(screen.getByRole('img', { name: 'Mural' })).toHaveAttribute('src', 'https://img.test/m.jpg')
    expect(screen.getByText('En Pasto')).toBeInTheDocument()
    expect(screen.getByLabelText('Taller')).toHaveAttribute('src', 'https://img.test/t.mp4')
  })

  it('un taller respaldado muestra sus insignias, oficios, contacto y colaboradores (RF41 a RF44)', async () => {
    mockedArtist.mockResolvedValue({
      ...ARTIST,
      profile_type: 'TALLER',
      is_endorsed: true,
      services: ['Barniz de Pasto'],
      contact: { ...ARTIST.contact!, phone: '+57 300 123 4567' },
      members: [{ name: 'Rosa', trade: 'Costurera', artist: null }],
    })
    renderPage()
    expect(await screen.findByText('Taller o agrupación')).toBeInTheDocument()
    expect(screen.getByText('Respaldo de Corpocarnaval')).toBeInTheDocument()
    expect(screen.getByText('Barniz de Pasto')).toBeInTheDocument()
    expect(getLink(/300 123 4567/)).toHaveAttribute('href', 'tel:+573001234567')
    // V-0035: ningún correo en el perfil público
    expect(document.querySelector('a[href^="mailto:"]')).toBeNull()
    expect(screen.getByRole('heading', { name: 'Colaboradores del taller' })).toBeInTheDocument()
    // Solo el administrador ve el botón del respaldo
    expect(screen.queryByText('Quitar respaldo')).not.toBeInTheDocument()
  })

  it('el administrador ve el botón para marcar el respaldo; un creador individual no lleva insignia de taller', async () => {
    useAuthStore.setState({ isAuthenticated: true, user: { role: 'admin' } as never })
    renderPage()
    expect(await findButton('Marcar respaldo')).toBeInTheDocument()
    expect(screen.queryByText('Taller o agrupación')).not.toBeInTheDocument()
    expect(screen.queryByText('Respaldo de Corpocarnaval')).not.toBeInTheDocument()
  })

  describe('quien también hace música (perfil híbrido)', () => {
    const MUSICO = { ...ARTIST, musician_slug: 'ana-musica', profile_image_url: undefined }

    it('muestra sus obras de arte y debajo las musicales, que llevan a su perfil de músico', async () => {
      mockedArtist.mockResolvedValue(MUSICO)
      vi.mocked(getMusicianWorks).mockResolvedValue([makeObraMusical({ id: 'w1', title: 'Canción del Galeras' })])
      renderPage()
      expect(await screen.findByRole('heading', { name: 'Obras musicales' })).toBeInTheDocument()
      expect(screen.getByRole('heading', { name: 'Obras de arte' })).toBeInTheDocument()
      expect(screen.queryByRole('heading', { name: 'Portafolio' })).not.toBeInTheDocument()
      expect(vi.mocked(getMusicianWorks)).toHaveBeenCalledWith('ana-musica')
      expect(screen.getByText('Canción del Galeras')).toBeInTheDocument()
      const musica = screen.getByRole('region', { name: 'Obras musicales' })
      expect(within(musica).getByRole('link', { name: 'Ana Barniz' })).toHaveAttribute('href', '/musicians/ana-musica')
    })

    it('la obra musical lleva la foto del perfil como portada cuando no tiene la suya', async () => {
      mockedArtist.mockResolvedValue({ ...MUSICO, profile_image_url: 'https://img.test/ana.jpg' })
      vi.mocked(getMusicianWorks).mockResolvedValue([makeObraMusical({ id: 'w1', title: 'Canción', thumbnail: '', youtube_url: '' })])
      renderPage()
      expect(await screen.findByRole('heading', { name: 'Obras musicales' })).toBeInTheDocument()
      const section = screen.getByRole('region', { name: 'Obras musicales' })
      expect(section.querySelector('img[src="https://img.test/ana.jpg"]')).not.toBeNull()
    })

    it('sin obras de arte no dice «Aún no hay obras publicadas»; sin obras musicales no aparece esa sección', async () => {
      mockedArtist.mockResolvedValue(MUSICO)
      mockedArtworks.mockResolvedValue(paginated([], { count: 0 }))
      vi.mocked(getMusicianWorks).mockResolvedValue([])
      renderPage()
      expect(await screen.findByText('Ana Barniz', { selector: 'h1' })).toBeInTheDocument()
      await waitFor(() => expect(vi.mocked(getMusicianWorks)).toHaveBeenCalled())
      expect(screen.queryByText('Aún no hay obras publicadas')).not.toBeInTheDocument()
      expect(screen.queryByRole('heading', { name: 'Obras musicales' })).not.toBeInTheDocument()
    })
  })

  it('sin fotos ni videos no muestra la sección', async () => {
    renderPage()
    await screen.findByText('Ana Barniz', { selector: 'h1' })
    await waitFor(() => expect(mockedPortfolio).toHaveBeenCalled())
    expect(screen.queryByRole('heading', { name: 'Fotos y videos' })).not.toBeInTheDocument()
  })

  it('muestra el perfil completo con redes, estadísticas y portafolio', async () => {
    renderPage()
    expect(screen.getByText('Cargando perfil…')).toBeInTheDocument()
    expect(await screen.findByText('Ana Barniz', { selector: 'h1' })).toBeInTheDocument()
    expect(mockedArtist).toHaveBeenCalledWith('ana-barniz')
    expect(mockedArtworks).toHaveBeenCalledWith({ artist: 'ana-barniz', page_size: 9 })
    expect(screen.getByText('Perfil público')).toBeInTheDocument()
    expect(screen.getByText('Pintura')).toBeInTheDocument()
    expect(screen.getByText('📍 Pasto')).toBeInTheDocument()
    expect(screen.getByText('Pintora de Pasto')).toBeInTheDocument()
    expect(screen.getByText('20 años de oficio')).toBeInTheDocument()
    expect(screen.getByAltText('Ana Barniz')).toHaveAttribute('src', 'https://img.test/ana.jpg')
    expect(getLink(/Instagram/)).toHaveAttribute('href', 'https://instagram.com/ana')
    expect(getLink(/Facebook/)).toHaveAttribute('href', 'https://facebook.com/ana')
    expect(getLink(/TikTok/)).toHaveAttribute('href', 'https://tiktok.com/@ana')
    expect(getLink(/Sitio web/)).toHaveAttribute('href', 'https://ana.test')
    expect(screen.getByText('42')).toBeInTheDocument()
    expect(screen.getByText('5')).toBeInTheDocument()
    expect((await screen.findByText('Volcán Galeras')).closest('a')).toHaveAttribute('href', '/artworks/art-1')
    expect(screen.getByText('Disponible')).toBeInTheDocument()
    expect(screen.queryByText(/Seguir artista/)).not.toBeInTheDocument()
  })

  it('perfil mínimo: inicial como avatar, sin redes, sin textos opcionales y portafolio vacío', async () => {
    mockedArtist.mockResolvedValue({
      ...ARTIST, profile_image_url: undefined, discipline: null, city: '', bio: '', trajectory: '', is_public: false,
      contact: null,
    })
    mockedArtworks.mockResolvedValue(paginated([], { count: 0 }))
    renderPage()
    expect(await screen.findByText('A')).toBeInTheDocument()
    expect(screen.queryByText('Perfil público')).not.toBeInTheDocument()
    expect(screen.queryByText(/📍/)).not.toBeInTheDocument()
    expect(screen.queryByText(/Instagram/)).not.toBeInTheDocument()
    expect(await screen.findByText('Aún no hay obras publicadas')).toBeInTheDocument()
    expect(getLink('← Explorar más artistas')).toHaveAttribute('href', '/artists')
    expect(screen.queryByText('Obras')).not.toBeInTheDocument()
  })

  it('etiquetas y variantes de estado de las obras y elección de imagen', async () => {
    mockedArtworks.mockResolvedValue(
      paginated([
        makeArtwork({ id: '1', title: 'En remate', status: 'EN_SUBASTA' }),
        makeArtwork({ id: '2', title: 'Vendida', status: 'VENDIDA', main_image_url: '' , images: [{ id: 'x', image_url: 'https://img.test/o0.jpg', order: 0 }] }),
        makeArtwork({ id: '3', title: 'Inactiva', status: 'INACTIVA', main_image_url: '', images: [{ id: 'y', image_url: 'https://img.test/o2.jpg', order: 2 }] }),
        makeArtwork({ id: '4', title: 'Sin imagen', main_image_url: '', images: [] }),
      ]),
    )
    renderPage()
    expect(await screen.findByText('En subasta')).toBeInTheDocument()
    expect(screen.getAllByText('Vendida').length).toBeGreaterThan(0)
    expect(screen.getByText('Inactiva', { selector: 'span' })).toBeInTheDocument()
    expect(screen.getByAltText('Vendida')).toHaveAttribute('src', 'https://img.test/o0.jpg')
    expect(screen.getByAltText('Inactiva')).toHaveAttribute('src', 'https://img.test/o2.jpg')
  })

  it('no encontrado: muestra el error y vuelve al directorio', async () => {
    mockedArtist.mockRejectedValue(new Error('404'))
    renderPage()
    expect(await screen.findByText('No se encontró este perfil de artista.')).toBeInTheDocument()
    expect(getLink('← Volver al directorio')).toHaveAttribute('href', '/artists')
  })

  it('con sesión: sigue y deja de seguir al artista con cambio inmediato del botón', async () => {
    useAuthStore.setState({ isAuthenticated: true })
    // Como el servidor: el perfil que se vuelve a pedir trae el estado que dejó el último «seguir»
    let sigue = false
    mockedArtist.mockImplementation(async () => ({ ...ARTIST, is_following: sigue }))
    mockedFollow.mockImplementation(async () => {
      sigue = !sigue
      return { detail: sigue ? 'Ahora sigues a Ana' : 'Dejaste de seguir', following: sigue }
    })
    renderPage()
    fireEvent.click(await findButton(/Seguir artista/))
    expect(await findButton(/Siguiendo/)).toBeInTheDocument()
    expect(toast.success).toHaveBeenCalledWith('Ahora sigues a Ana')
    expect(mockedFollow).toHaveBeenCalledWith('ana-barniz')
    fireEvent.click(getButton(/Siguiendo/))
    expect(await findButton(/Seguir artista/)).toBeInTheDocument()
    expect(toast.success).toHaveBeenCalledWith('Dejaste de seguir')
  })

  it('si el artista ya es seguido arranca como "Siguiendo"; si falla el cambio avisa', async () => {
    useAuthStore.setState({ isAuthenticated: true })
    mockedArtist.mockResolvedValue({ ...ARTIST, is_following: true })
    mockedFollow.mockRejectedValue(new Error('x'))
    renderPage()
    fireEvent.click(await findButton(/Siguiendo/))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('No se pudo actualizar el seguimiento.'))
    expect(getButton(/Siguiendo/)).toBeInTheDocument()
  })

  it('sin is_following definido se asume que no lo sigue', async () => {
    useAuthStore.setState({ isAuthenticated: true })
    mockedArtist.mockResolvedValue({ ...ARTIST, is_following: undefined })
    renderPage()
    expect(await findButton(/Seguir artista/)).toBeInTheDocument()
  })
})
