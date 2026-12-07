import { describe, it, expect, vi, beforeAll, beforeEach, afterEach } from 'vitest'
import { act, screen, waitFor } from '@testing-library/react'

import { getRecommendations } from '@/api/recommendations.api'

import HomePage from '@/pages/home/HomePage'
import { useAuthStore } from '@/store/authStore'
import { renderWithProviders } from '@/test/render'
import type { User } from '@/types'

vi.mock('@/api/recommendations.api', () => ({
  getRecommendations: vi.fn().mockResolvedValue({ artworks: [], events: [], music: [] }),
}))

vi.mock('@/components/events/event-calendar', () => ({
  EventCalendar: ({ showCreateButton }: { showCreateButton: boolean }) => <div>calendario:{String(showCreateButton)}</div>,
}))

function signIn(user: Partial<User> | null) {
  useAuthStore.setState({ user: user as User | null, isAuthenticated: Boolean(user) })
}

describe('HomePage', () => {
  // El calendario y las dos secciones de recomendaciones se cargan con import() (lazy). Con toda la suite en paralelo y
  // la cobertura, transformar esos módulos la primera vez podía tardar más que la espera de findBy (1 s) y la prueba
  // fallaba sin que el inicio hiciera nada mal. Se cargan una vez antes de todo: las pruebas miden qué muestra el inicio
  // y cuándo pide los datos, no cuánto tarda Vite en compilar.
  beforeAll(async () => {
    await Promise.all([
      import('@/components/events/event-calendar'),
      import('@/components/home/recommendations-section'),
      import('@/components/home/music-recommendations-section'),
    ])
  })

  beforeEach(() => {
    localStorage.clear()
    signIn(null)
  })

  it('invitado: ofrece iniciar sesión y crear cuenta, y las cuatro secciones', async () => {
    renderWithProviders(<HomePage />)
    // Consultas de texto + closest('a'): getByRole calcula nombres accesibles de toda la página y con carga tardaba más que el tiempo de espera
    expect(screen.getByText('Nariño Cultura', { selector: 'h1' })).toBeInTheDocument()
    expect(screen.getByText('Iniciar sesión').closest('a')).toHaveAttribute('href', '/login')
    expect(screen.getByText('Crear cuenta').closest('a')).toHaveAttribute('href', '/register')
    expect(screen.queryByText('Ir a mi panel')).not.toBeInTheDocument()
    expect(screen.getByText(/Ver catálogo/).closest('a')).toHaveAttribute('href', '/artworks')
    expect(screen.getByText(/Ver tienda/).closest('a')).toHaveAttribute('href', '/marketplace')
    expect(screen.getByText(/Ver subastas/).closest('a')).toHaveAttribute('href', '/auctions')
    expect(screen.getByText(/Ver eventos/).closest('a')).toHaveAttribute('href', '/events')
    expect(screen.getByAltText(/Carnaval de Negros y Blancos/)).toBeInTheDocument()
    expect(await screen.findByText('calendario:false')).toBeInTheDocument()
  })

  it.each([
    ['admin', { id: 'u1' }, '/admin/dashboard', 'true'],
    ['cultural_manager', { id: 'u1' }, '/events', 'true'],
    ['buyer', { id: 'u1' }, '/marketplace', 'false'],
    ['artist', { id: 'u1' }, '/dashboard', 'false'],
    ['artist', {}, '/dashboard', 'false'],
  ])('con sesión como %s (%o) el botón lleva a %s y el calendario permite crear = %s', async (role, extra, path, canCreate) => {
    signIn({ role: role as User['role'], ...extra })
    renderWithProviders(<HomePage />)
    expect(screen.getByText('Ir a mi panel').closest('a')).toHaveAttribute('href', path)
    expect(screen.queryByText('Iniciar sesión')).not.toBeInTheDocument()
    expect(await screen.findByText(`calendario:${canCreate}`)).toBeInTheDocument()
  })

  it('una artista con disciplina elegida va a su panel de perfil', () => {
    localStorage.setItem('artist_discipline_u1', 'pintor')
    signIn({ role: 'artist', id: 'u1' })
    renderWithProviders(<HomePage />)
    expect(screen.getByText('Ir a mi panel').closest('a')).toHaveAttribute('href', '/dashboard/profile')
  })

  describe('recomendaciones bajo el pliegue', () => {
    type Aviso = (entries: Partial<IntersectionObserverEntry>[]) => void
    let observadores: Aviso[]
    const avisar: Aviso = (entries) => observadores.forEach((cb) => cb(entries))
    beforeEach(() => {
      vi.mocked(getRecommendations).mockClear()
      observadores = []
      vi.stubGlobal(
        'IntersectionObserver',
        class {
          constructor(cb: Aviso) {
            observadores.push(cb)
          }
          observe() {}
          disconnect() {}
        },
      )
    })
    afterEach(() => vi.unstubAllGlobals())

    it('no se piden a la API hasta que la sección se acerca a la pantalla (no compiten con el LCP)', async () => {
      // Con algo que mostrar en las dos secciones, la prueba espera a que las dos carguen: antes terminaba con la
      // primera petición y la carga diferida de la música a veces quedaba fuera de la cobertura
      vi.mocked(getRecommendations).mockResolvedValueOnce({
        artworks: [],
        events: [{ id: 'ev1', title: 'Concierto andino', start_date: '2026-12-05T19:00:00Z', recommendation_reason: 'EVENT_TYPE' }],
        music: [
          {
            id: 't1',
            title: 'Cumbre del Galeras',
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
            musician: { id: 'm1', slug: 'tierra', artistic_name: 'Tierra de Volcanes', avatar_url: '', genres: [], followers_count: 0, is_following: false },
          },
        ],
      } as never)
      renderWithProviders(<HomePage />)
      expect(screen.getByAltText(/Carnaval de Negros y Blancos/)).toBeInTheDocument()
      expect(getRecommendations).not.toHaveBeenCalled()

      // Las recomendaciones y el calendario observan cada uno lo suyo: el aviso llega a todos
      act(() => avisar([{ isIntersecting: true }]))

      await waitFor(() => expect(getRecommendations).toHaveBeenCalledTimes(1))
      expect(await screen.findByText('Populares esta semana')).toBeInTheDocument()
      expect(await screen.findByText('Cumbre del Galeras')).toBeInTheDocument()
    })
  })
})
