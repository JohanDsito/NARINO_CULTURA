import { describe, it, expect, vi, beforeEach } from 'vitest'
import { fireEvent, screen, waitFor } from '@testing-library/react'
import { useNavigate } from 'react-router-dom'
import { toast } from 'sonner'

import { followMusician, getMusicianBySlug, getMusicianWorks, registerWorkView } from '@/api/musicians.api'
import { getArtworks } from '@/api/artworks.api'
import MusicianProfilePage from '@/pages/musicians/MusicianProfilePage'
import { makeArtwork, paginated } from '@/test/fixtures'
import { useAuthStore } from '@/store/authStore'
import { renderWithProviders } from '@/test/render'
import type { MusicalWork, MusicianProfile } from '@/types'

vi.mock('@/api/musicians.api', () => ({
  getMusicianBySlug: vi.fn(),
  getMusicianWorks: vi.fn(),
  followMusician: vi.fn(),
  getMusicianReviews: vi.fn().mockResolvedValue([]),
  addMusicianReview: vi.fn(),
  registerWorkView: vi.fn().mockResolvedValue(undefined),
}))
vi.mock('sonner', () => ({ toast: { error: vi.fn(), success: vi.fn() } }))
vi.mock('@/api/artworks.api', () => ({ getArtworks: vi.fn() }))

const mockedMusician = vi.mocked(getMusicianBySlug)
const mockedWorks = vi.mocked(getMusicianWorks)
const mockedFollow = vi.mocked(followMusician)

const MUSICIAN = {
  id: 'm1',
  slug: 'duo-andino',
  artistic_name: 'Dúo Andino',
  aggregation_type: 'DUO',
  city: 'Ipiales',
  region: 'Nariño',
  founding_year: 2010,
  bio: 'Música de los Andes',
  genres: [{ id: 1, name: 'Folclor', slug: 'f', description: '', icon: '🪕' }],
  spotify_url: 'https://open.spotify.com/a',
  soundcloud_url: 'https://soundcloud.com/a',
  apple_music_url: 'https://music.apple.com/a',
  // V-0035: el contacto sale de la cuenta, solo si lo publicó
  contact: {
    website_url: 'https://duo.test',
    instagram_url: 'https://www.instagram.com/duoandino',
    facebook_url: '',
    tiktok_url: '',
    youtube_url: 'https://youtube.com/a',
    phone: '+57 312 000 0000',
  },
  profile_image_url: 'https://img.test/d.jpg',
  is_verified: true,
  followers_count: 33,
} as MusicianProfile

function work(overrides: Partial<MusicalWork>): MusicalWork {
  return {
    id: 'w', title: 'Obra', work_type: 'STUDIO', youtube_url: '', soundcloud_embed: '', spotify_track_url: '',
    thumbnail: '', description: '', views_count: 0, is_featured: false, ...overrides,
  } as MusicalWork
}

function renderPage() {
  return renderWithProviders(<MusicianProfilePage />, { route: '/musicians/duo-andino', path: '/musicians/:slug' })
}

describe('MusicianProfilePage', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    useAuthStore.setState({ isAuthenticated: false })
    mockedMusician.mockResolvedValue(MUSICIAN)
    mockedWorks.mockResolvedValue([])
  })

  describe('quien también es artista (perfil híbrido)', () => {
    it('muestra sus obras de arte debajo de las musicales', async () => {
      mockedMusician.mockResolvedValue({ ...MUSICIAN, artist_profile_slug: 'ana' })
      vi.mocked(getArtworks).mockResolvedValue(paginated([makeArtwork({ id: 'a1', title: 'Luna' })]))
      renderPage()
      expect(await screen.findByRole('heading', { name: 'Obras de arte' })).toBeInTheDocument()
      expect(vi.mocked(getArtworks)).toHaveBeenCalledWith({ artist: 'ana', page_size: 9 })
      expect(screen.getByText('Luna')).toBeInTheDocument()
    })

    it('sin obras de arte no aparece la sección; sin perfil de artista ni se piden', async () => {
      mockedMusician.mockResolvedValue({ ...MUSICIAN, artist_profile_slug: 'ana' })
      vi.mocked(getArtworks).mockResolvedValue(paginated([]))
      renderPage()
      expect(await screen.findByText('Dúo Andino', { selector: 'h1' })).toBeInTheDocument()
      await waitFor(() => expect(vi.mocked(getArtworks)).toHaveBeenCalled())
      expect(screen.queryByRole('heading', { name: 'Obras de arte' })).not.toBeInTheDocument()
    })
  })

  it('muestra el perfil completo con redes y sin obras', async () => {
    renderPage()
    expect(screen.getByText('Cargando perfil del músico…')).toBeInTheDocument()
    expect(await screen.findByText('Dúo Andino', { selector: 'h1' })).toBeInTheDocument()
    expect(mockedMusician).toHaveBeenCalledWith('duo-andino')
    expect(mockedWorks).toHaveBeenCalledWith('duo-andino')
    expect(screen.getAllByText('Dúo')[0]).toBeInTheDocument()
    expect(screen.getByText('Verificado')).toBeInTheDocument()
    expect(screen.getByText(/Ipiales, Nariño · Desde 2010/)).toBeInTheDocument()
    expect(screen.getByText(/Folclor/)).toBeInTheDocument()
    expect(screen.getByText('Música de los Andes')).toBeInTheDocument()
    expect(screen.getByAltText('Dúo Andino')).toHaveAttribute('src', 'https://img.test/d.jpg')
    const hrefOf = (label: string) => screen.getByText(label).closest('a')?.getAttribute('href')
    expect(hrefOf('Spotify')).toBe('https://open.spotify.com/a')
    expect(hrefOf('YouTube')).toBe('https://youtube.com/a')
    expect(hrefOf('SoundCloud')).toBe('https://soundcloud.com/a')
    expect(hrefOf('Apple Music')).toBe('https://music.apple.com/a')
    expect(hrefOf('Instagram')).toBe('https://www.instagram.com/duoandino')
    expect(hrefOf('Sitio web')).toBe('https://duo.test')
    expect(screen.getByRole('link', { name: /312 000 0000/ })).toHaveAttribute('href', 'tel:+573120000000')
    expect(screen.getByText('33')).toBeInTheDocument()
    expect(await screen.findByText('Aún no hay obras publicadas')).toBeInTheDocument()
    expect(screen.queryByText('Seguir')).not.toBeInTheDocument()
  })

  it('perfil mínimo: inicial, tipo desconocido, sin año, géneros, bio ni redes', async () => {
    mockedMusician.mockResolvedValue({
      ...MUSICIAN, profile_image_url: '', is_verified: false, founding_year: undefined, genres: [], bio: '',
      spotify_url: '', soundcloud_url: '', apple_music_url: '', contact: null,
      aggregation_type: 'OTRO' as MusicianProfile['aggregation_type'],
    })
    renderPage()
    expect(await screen.findByText('D', { selector: 'span' })).toBeInTheDocument()
    expect(screen.getByText('OTRO')).toBeInTheDocument()
    expect(screen.queryByText('Verificado')).not.toBeInTheDocument()
    expect(screen.queryByText(/Desde/)).not.toBeInTheDocument()
    expect(screen.queryByRole('link', { name: /Spotify/ })).not.toBeInTheDocument()
    expect(document.querySelector('a[href^="tel:"]')).toBeNull()
  })

  it('obras: videos con embed o enlace, y música con enlaces, duración, año y destacada', async () => {
    mockedWorks.mockResolvedValue([
      work({ id: 'v1', title: 'Video embed', work_type: 'VIDEO', youtube_url: 'https://youtu.be/abc123' }),
      work({ id: 'v2', title: 'Video sin id', work_type: 'VIDEO', youtube_url: 'https://example.com/video' }),
      work({
        id: 'a1', title: 'Pista completa', work_type: 'STUDIO', thumbnail: 'https://img.test/t.jpg', is_featured: true,
        release_date: '2024-05-05', duration_seconds: 185, description: 'Descripción de la pista',
        spotify_track_url: 'https://open.spotify.com/t', soundcloud_embed: 'https://soundcloud.com/t', youtube_url: 'https://youtube.com/t',
      }),
      work({ id: 'a2', title: 'Pista simple', work_type: 'PODCAST', soundcloud_embed: '<iframe></iframe>', duration_seconds: 0 }),
      work({ id: 'a3', title: 'Pista rara', work_type: 'RARA' as MusicalWork['work_type'] }),
    ])
    renderPage()
    expect(await screen.findByTitle('Video embed')).toHaveAttribute('src', 'https://www.youtube-nocookie.com/embed/abc123')
    expect(screen.getByRole('link', { name: /Video sin id/ })).toHaveAttribute('href', 'https://example.com/video')
    expect(screen.getByText('Videos')).toBeInTheDocument()
    expect(screen.getByText('Música')).toBeInTheDocument()
    expect(screen.getByText(/Estudio · 2024 · 3:05/)).toBeInTheDocument()
    expect(screen.getByAltText('Pista completa')).toHaveAttribute('src', 'https://img.test/t.jpg')
    expect(screen.getByText('Destacada')).toBeInTheDocument()
    expect(screen.getByText('Descripción de la pista')).toBeInTheDocument()
    const links = screen.getAllByRole('link').map((a) => a.getAttribute('href'))
    expect(links).toEqual(expect.arrayContaining(['https://open.spotify.com/t', 'https://soundcloud.com/t', 'https://youtube.com/t']))
    expect(screen.getByText('Podcast')).toBeInTheDocument()
    expect(screen.getByText('RARA')).toBeInTheDocument()
    expect(screen.getByText('5', { selector: 'p.text-azul' })).toBeInTheDocument()
  })

  it('abrir una obra en Spotify, SoundCloud o YouTube cuenta una vista (con sesión, una vez por obra)', async () => {
    useAuthStore.setState({ isAuthenticated: true })
    sessionStorage.clear()
    mockedWorks.mockResolvedValue([
      work({ id: 'v2', title: 'Video sin id', work_type: 'VIDEO', youtube_url: 'https://example.com/video' }),
      work({ id: 'a1', title: 'Pista', work_type: 'STUDIO', spotify_track_url: 'https://open.spotify.com/t', soundcloud_embed: 'https://soundcloud.com/t' }),
    ])
    renderPage()
    fireEvent.click(await screen.findByRole('link', { name: /Video sin id/ }))
    const pista = screen.getAllByRole('link').filter((a) => a.getAttribute('href')?.includes('spotify') || a.getAttribute('href')?.includes('soundcloud.com/t'))
    pista.forEach((a) => fireEvent.click(a))
    expect(vi.mocked(registerWorkView).mock.calls).toEqual([['v2'], ['a1']])
  })

  it('solo obras de audio: no hay sección de videos; solo videos sin enlace de YouTube cuentan como obra pero no se listan', async () => {
    mockedWorks.mockResolvedValue([work({ id: 'v0', title: 'Video vacío', work_type: 'VIDEO', youtube_url: '' })])
    renderPage()
    await screen.findByText('Dúo Andino', { selector: 'h1' })
    await waitFor(() => expect(screen.queryByText('Aún no hay obras publicadas')).not.toBeInTheDocument())
    expect(screen.queryByText('Videos')).not.toBeInTheDocument()
    expect(screen.queryByText('Música')).not.toBeInTheDocument()
  })

  it('no encontrado: error y enlace al directorio', async () => {
    mockedMusician.mockRejectedValue(new Error('404'))
    renderPage()
    expect(await screen.findByText('No se encontró este perfil.')).toBeInTheDocument()
    expect(screen.getByRole('link', { name: '← Volver a músicos' })).toHaveAttribute('href', '/musicians')
  })

  it('con sesión: sigue y deja de seguir con el estado que responde el servidor; si falla avisa', async () => {
    useAuthStore.setState({ isAuthenticated: true })
    renderPage()
    const seguir = await screen.findByRole('button', { name: /Seguir/ })
    // El servidor devuelve el perfil ya con is_following al volver a consultarlo
    mockedMusician.mockResolvedValue({ ...MUSICIAN, is_following: true })
    mockedFollow.mockResolvedValueOnce({ detail: 'Ahora sigues al músico', following: true })
    fireEvent.click(seguir)
    expect(await screen.findByRole('button', { name: /Siguiendo/ })).toBeInTheDocument()
    expect(toast.success).toHaveBeenCalledWith('Ahora sigues al músico')
    expect(mockedFollow).toHaveBeenCalledWith('duo-andino')

    mockedMusician.mockResolvedValue({ ...MUSICIAN, is_following: false })
    mockedFollow.mockResolvedValueOnce({ detail: 'Dejaste de seguir al músico', following: false })
    fireEvent.click(screen.getByRole('button', { name: /Siguiendo/ }))
    expect(await screen.findByRole('button', { name: /Seguir/ })).toBeInTheDocument()

    mockedFollow.mockRejectedValueOnce(new Error('x'))
    fireEvent.click(screen.getByRole('button', { name: /Seguir/ }))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('No se pudo actualizar el seguimiento.'))
  })

  it('al abrir el perfil de un músico que ya sigue, el botón dice "Siguiendo" (is_following del servidor)', async () => {
    useAuthStore.setState({ isAuthenticated: true })
    mockedMusician.mockResolvedValue({ ...MUSICIAN, is_following: true })
    renderPage()
    expect(await screen.findByRole('button', { name: /Siguiendo/ })).toBeInTheDocument()
  })

  it('el estado de seguimiento no pasa de un músico al siguiente al cambiar de perfil', async () => {
    useAuthStore.setState({ isAuthenticated: true })
    let aSeguido = false
    mockedMusician.mockImplementation(async (slug) =>
      slug === 'a'
        ? ({ ...MUSICIAN, slug: 'a', artistic_name: 'Músico A', is_following: aSeguido } as MusicianProfile)
        : ({ ...MUSICIAN, slug: 'b', artistic_name: 'Músico B', is_following: false } as MusicianProfile),
    )
    function Harness() {
      const navigate = useNavigate()
      return (
        <>
          <button onClick={() => navigate('/musicians/b')}>ir-a-b</button>
          <MusicianProfilePage />
        </>
      )
    }
    renderWithProviders(<Harness />, { route: '/musicians/a', path: '/musicians/:slug' })

    const seguir = await screen.findByRole('button', { name: /Seguir/ })
    aSeguido = true
    mockedFollow.mockResolvedValueOnce({ detail: 'Ahora sigues al músico', following: true })
    fireEvent.click(seguir)
    await waitFor(() => expect(mockedFollow).toHaveBeenCalledWith('a'))
    expect(await screen.findByRole('button', { name: /Siguiendo/ })).toBeInTheDocument()

    fireEvent.click(screen.getByText('ir-a-b'))
    expect(await screen.findByText('Músico B', { selector: 'h1' })).toBeInTheDocument()
    expect(screen.getByRole('button', { name: /Seguir/ })).toBeInTheDocument()
    expect(screen.queryByRole('button', { name: /Siguiendo/ })).not.toBeInTheDocument()
  })

  it('si el perfil ya no está en la caché cuando responde el servidor, no inventa uno', async () => {
    useAuthStore.setState({ isAuthenticated: true })
    let resolve!: (v: { detail: string; following: boolean }) => void
    mockedFollow.mockReturnValueOnce(new Promise((r) => (resolve = r)))
    const { queryClient } = renderPage()
    fireEvent.click(await screen.findByRole('button', { name: /Seguir/ }))
    await waitFor(() => expect(mockedFollow).toHaveBeenCalled())

    queryClient.removeQueries({ queryKey: ['musician', 'duo-andino'] })
    resolve({ detail: 'Ahora sigues al músico', following: true })

    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Ahora sigues al músico'))
  })

  it('si se cambia de músico con la petición en curso, el resultado se guarda en el músico que se siguió', async () => {
    useAuthStore.setState({ isAuthenticated: true })
    mockedMusician.mockImplementation(async (slug) =>
      ({ ...MUSICIAN, slug, artistic_name: slug === 'a' ? 'Músico A' : 'Músico B', is_following: false }) as MusicianProfile,
    )
    let resolveFollow!: (v: { detail: string; following: boolean }) => void
    mockedFollow.mockReturnValueOnce(new Promise((r) => (resolveFollow = r)))
    function Harness() {
      const navigate = useNavigate()
      return (
        <>
          <button onClick={() => navigate('/musicians/b')}>ir-a-b</button>
          <MusicianProfilePage />
        </>
      )
    }
    const { queryClient } = renderWithProviders(<Harness />, { route: '/musicians/a', path: '/musicians/:slug' })

    fireEvent.click(await screen.findByRole('button', { name: /Seguir/ }))
    await waitFor(() => expect(mockedFollow).toHaveBeenCalledWith('a'))
    fireEvent.click(screen.getByText('ir-a-b'))
    expect(await screen.findByText('Músico B', { selector: 'h1' })).toBeInTheDocument()

    resolveFollow({ detail: 'Ahora sigues al músico', following: true })
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Ahora sigues al músico'))

    expect(queryClient.getQueryData<MusicianProfile>(['musician', 'a'])?.is_following).toBe(true)
    expect(queryClient.getQueryData<MusicianProfile>(['musician', 'b'])?.is_following).toBe(false)
    expect(screen.getByRole('button', { name: /Seguir/ })).toBeInTheDocument()
    expect(screen.queryByRole('button', { name: /Siguiendo/ })).not.toBeInTheDocument()
  })
})
