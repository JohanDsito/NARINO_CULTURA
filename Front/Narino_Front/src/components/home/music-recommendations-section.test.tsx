import { beforeEach, describe, expect, it, vi } from 'vitest'
import { fireEvent, screen, waitFor, within } from '@testing-library/react'
import { toast } from 'sonner'

import { followMusician } from '@/api/musicians.api'
import { getRecommendations, type RecommendedMusic } from '@/api/recommendations.api'
import { MusicRecommendationsSection } from '@/components/home/music-recommendations-section'
import { useAuthStore } from '@/store/authStore'
import { renderWithProviders } from '@/test/render'
import { youtubeId } from '@/utils/youtube'

vi.mock('@/api/recommendations.api', () => ({ getRecommendations: vi.fn() }))
vi.mock('@/api/musicians.api', () => ({ followMusician: vi.fn() }))
vi.mock('sonner', () => ({ toast: { error: vi.fn(), success: vi.fn() } }))

const mocked = vi.mocked(getRecommendations)
const seguir = vi.mocked(followMusician)

function tema(id: string, extra: Partial<RecommendedMusic> = {}, musico: Partial<RecommendedMusic['musician']> = {}): RecommendedMusic {
  return {
    id,
    title: `Tema ${id}`,
    work_type: 'STUDIO',
    youtube_url: '',
    soundcloud_embed: '',
    spotify_track_url: '',
    audio_file: '',
    thumbnail: '',
    description: '',
    views_count: 0,
    is_featured: false,
    created_at: '',
    updated_at: '',
    recommendation_reason: 'NEW',
    musician: {
      id: 'm1',
      slug: 'los-andinos',
      artistic_name: 'Los Andinos',
      avatar_url: '',
      genres: ['Andina', 'Rock'],
      followers_count: 4,
      is_following: false,
      ...musico,
    },
    ...extra,
  }
}

const datos = (music: RecommendedMusic[]) => ({ artworks: [], events: [], music })

describe('MusicRecommendationsSection (V-0033)', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    localStorage.clear()
  })

  it('con sesión: «Música recomendada para ti» con el reproductor de cada tema, su músico, géneros y motivo', async () => {
    mocked.mockResolvedValue(
      datos([
        tema('v', { youtube_url: 'https://youtu.be/abc123', recommendation_reason: 'FOLLOWED_MUSICIAN' }),
        tema('a', { audio_file: 'https://cdn.example.com/a.mp3', thumbnail: 'https://cdn.example.com/a.jpg' }),
        tema('l', { spotify_track_url: 'https://open.spotify.com/track/x', soundcloud_embed: '<iframe>' }, { avatar_url: 'https://cdn.example.com/m.jpg' }),
        tema('s', { soundcloud_embed: 'https://soundcloud.com/x', recommendation_reason: 'MOST_FOLLOWED' }),
      ]),
    )
    renderWithProviders(<MusicRecommendationsSection signedIn />)
    expect(await screen.findByRole('heading', { name: 'Música recomendada para ti' })).toBeInTheDocument()
    const tarjetas = within(screen.getByRole('list', { name: 'Temas recomendados' })).getAllByRole('listitem')

    // Video: el mismo reproductor de YouTube del perfil del músico
    expect(within(tarjetas[0]).getByTitle('Tema v')).toHaveAttribute('src', 'https://www.youtube-nocookie.com/embed/abc123')
    expect(within(tarjetas[0]).getByText('Músico que sigues')).toBeInTheDocument()
    expect(within(tarjetas[0]).getByRole('link', { name: 'Los Andinos' })).toHaveAttribute('href', '/musicians/los-andinos')
    expect(within(tarjetas[0]).getByText('Andina · Rock')).toBeInTheDocument()
    // Audio: portada y reproductor
    expect(within(tarjetas[1]).getByLabelText('Escuchar Tema a')).toHaveAttribute('src', 'https://cdn.example.com/a.mp3')
    expect(tarjetas[1].querySelector('img')).toHaveAttribute('src', 'https://cdn.example.com/a.jpg')
    // Sin audio ni video: enlaces externos (un embed que no es un enlace no se muestra) y la foto del músico de portada
    expect(within(tarjetas[2]).getByRole('link', { name: 'Spotify' })).toHaveAttribute('href', 'https://open.spotify.com/track/x')
    expect(within(tarjetas[2]).queryByRole('link', { name: 'SoundCloud' })).not.toBeInTheDocument()
    expect(tarjetas[2].querySelector('img')).toHaveAttribute('src', 'https://cdn.example.com/m.jpg')
    expect(within(tarjetas[3]).getByRole('link', { name: 'SoundCloud' })).toBeInTheDocument()
    expect(within(tarjetas[3]).getByText('Lo más seguido')).toBeInTheDocument()
    expect(screen.getAllByRole('button', { name: /Seguir a Los Andinos/ })).toHaveLength(4)
  })

  it('sin sesión: otro título y sin «Seguir»', async () => {
    mocked.mockResolvedValue(datos([tema('a')]))
    renderWithProviders(<MusicRecommendationsSection signedIn={false} />)
    expect(await screen.findByRole('heading', { name: 'Música nueva y lo más seguido' })).toBeInTheDocument()
    expect(screen.queryByRole('button')).not.toBeInTheDocument()
  })

  it('V-0035: el administrador ve la música pero no «Seguir»', async () => {
    useAuthStore.setState({ user: { id: 'a', role: 'admin' } as never })
    mocked.mockResolvedValue(datos([tema('a')]))
    renderWithProviders(<MusicRecommendationsSection signedIn />)
    expect(await screen.findByText('Tema a')).toBeInTheDocument()
    expect(screen.queryByRole('button', { name: /Seguir a/ })).not.toBeInTheDocument()
    useAuthStore.setState({ user: null })
  })

  it('sin música, o con un error, la sección no aparece', async () => {
    mocked.mockResolvedValueOnce(datos([]))
    const { unmount } = renderWithProviders(<MusicRecommendationsSection signedIn />)
    await vi.waitFor(() => expect(mocked).toHaveBeenCalled())
    expect(screen.queryByRole('heading')).not.toBeInTheDocument()
    unmount()
    mocked.mockRejectedValueOnce(new Error('red'))
    renderWithProviders(<MusicRecommendationsSection signedIn />)
    await vi.waitFor(() => expect(mocked).toHaveBeenCalledTimes(2))
    expect(screen.queryByRole('heading')).not.toBeInTheDocument()
  })

  it('«Seguir» guarda lo que respondió el servidor en todas las tarjetas de ese músico, y avisa si falla', async () => {
    mocked.mockResolvedValue(datos([tema('a'), tema('b'), tema('c', {}, { slug: 'otro', artistic_name: 'Otro' })]))
    seguir.mockResolvedValue({ detail: 'ok', following: true })
    renderWithProviders(<MusicRecommendationsSection signedIn />)
    fireEvent.click((await screen.findAllByRole('button', { name: 'Seguir a Los Andinos' }))[0])
    await waitFor(() => expect(screen.getAllByRole('button', { name: 'Dejar de seguir a Los Andinos' })).toHaveLength(2))
    expect(seguir).toHaveBeenCalledWith('los-andinos')
    for (const boton of screen.getAllByRole('button', { name: 'Dejar de seguir a Los Andinos' })) {
      expect(boton).toHaveAttribute('aria-pressed', 'true')
    }
    expect(screen.getByRole('button', { name: 'Seguir a Otro' })).toHaveAttribute('aria-pressed', 'false')

    seguir.mockRejectedValue(new Error('x'))
    fireEvent.click(screen.getByRole('button', { name: 'Seguir a Otro' }))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('No se pudo actualizar el seguimiento.'))
  })

  it('youtubeId reconoce los enlaces de YouTube y nada más', () => {
    expect(youtubeId('https://www.youtube.com/watch?v=xyz&t=3')).toBe('xyz')
    expect(youtubeId('https://www.youtube.com/embed/qq')).toBe('qq')
    expect(youtubeId('https://vimeo.com/1')).toBeNull()
    expect(youtubeId(undefined)).toBeNull()
  })
})
