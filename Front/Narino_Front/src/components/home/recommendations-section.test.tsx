import { beforeEach, describe, expect, it, vi } from 'vitest'
import { screen } from '@testing-library/react'

import { getRecommendations } from '@/api/recommendations.api'
import { RecommendationsSection } from '@/components/home/recommendations-section'
import { makeArtwork } from '@/test/fixtures'
import { renderWithProviders } from '@/test/render'

vi.mock('@/api/recommendations.api', () => ({ getRecommendations: vi.fn() }))

const mocked = vi.mocked(getRecommendations)
const evento = {
  id: 'ev1',
  title: 'Concierto andino',
  start_date: '2026-12-05T19:00:00Z',
  recommendation_reason: 'EVENT_TYPE',
} as never

describe('RecommendationsSection (RF31)', () => {
  beforeEach(() => {
    mocked.mockReset()
    localStorage.clear()
  })

  it('con sesión: «Recomendado para ti», obras y eventos con su motivo, y manda las categorías recientes', async () => {
    localStorage.setItem('nc_categorias_recientes', '[4,2]')
    mocked.mockResolvedValue({
      artworks: [
        { ...makeArtwork({ id: 'a1', title: 'Del seguido' }), recommendation_reason: 'FOLLOWED_ARTIST' },
        { ...makeArtwork({ id: 'a2', title: 'Rara' }), recommendation_reason: 'DESCONOCIDO' as never },
      ],
      events: [evento],
      music: [],
    })
    renderWithProviders(<RecommendationsSection signedIn />)
    expect(await screen.findByText('Recomendado para ti')).toBeInTheDocument()
    expect(mocked).toHaveBeenCalledWith([4, 2])
    expect(screen.getByText('Del seguido').closest('a')).toHaveAttribute('href', '/artworks/a1')
    expect(screen.getByText('Artista que sigues')).toBeInTheDocument()
    expect(screen.getByText('Recomendado')).toBeInTheDocument()
    expect(screen.getByText('Concierto andino').closest('a')).toHaveAttribute('href', '/events/ev1')
    expect(screen.getByText('Por tus eventos')).toBeInTheDocument()
  })

  it('sin sesión: «Populares esta semana», y sin eventos no pinta la lista', async () => {
    mocked.mockResolvedValue({
      artworks: [{ ...makeArtwork({ title: 'Popular' }), recommendation_reason: 'POPULAR' }],
      events: [],
      music: [],
    })
    renderWithProviders(<RecommendationsSection signedIn={false} />)
    expect(await screen.findByText('Populares esta semana')).toBeInTheDocument()
    expect(screen.getByText('Popular esta semana')).toBeInTheDocument()
    expect(screen.queryByLabelText('Eventos recomendados')).not.toBeInTheDocument()
  })

  it('solo eventos: no pinta la grilla de obras', async () => {
    mocked.mockResolvedValue({ artworks: [], events: [evento], music: [] })
    renderWithProviders(<RecommendationsSection signedIn />)
    expect(await screen.findByText('Concierto andino')).toBeInTheDocument()
    expect(screen.queryByText('Volcán Galeras')).not.toBeInTheDocument()
  })

  it('sin recomendaciones o con un error, la sección no aparece', async () => {
    mocked.mockResolvedValueOnce({ artworks: [], events: [], music: [] })
    const { unmount } = renderWithProviders(<RecommendationsSection signedIn />)
    await vi.waitFor(() => expect(mocked).toHaveBeenCalled())
    expect(screen.queryByText('Recomendado para ti')).not.toBeInTheDocument()
    unmount()
    mocked.mockRejectedValueOnce(new Error('red'))
    renderWithProviders(<RecommendationsSection signedIn={false} />)
    await vi.waitFor(() => expect(mocked).toHaveBeenCalledTimes(2))
    expect(screen.queryByText('Populares esta semana')).not.toBeInTheDocument()
  })
})
