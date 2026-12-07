import { describe, it, expect, beforeEach, vi } from 'vitest'
import { QueryClient, QueryClientProvider } from '@tanstack/react-query'
import { render, screen, waitFor, fireEvent } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { MemoryRouter } from 'react-router-dom'

import {
  createArtistProfile,
  getMyArtistProfile,
  updateArtistProfile,
} from '@/api/artists.api'

import ArtistDashboardPage from '@/pages/artist/ArtistDashboardPage'
import { useAuthStore } from '@/store/authStore'
import { getButton } from '@/test/queries'

vi.mock('@/api/artists.api', () => ({
  createArtistProfile: vi.fn(),
  getMyArtistProfile: vi.fn(),
  updateArtistProfile: vi.fn(),
  uploadArtistProfileImage: vi.fn(),
  getArtistFollowers: vi.fn(),
  getMyFollowing: vi.fn(),
}))

vi.mock('sonner', () => ({
  toast: {
    error: vi.fn(),
    success: vi.fn(),
  },
}))

const mockedCreateArtistProfile = vi.mocked(
  createArtistProfile,
)

const mockedGetMyArtistProfile = vi.mocked(
  getMyArtistProfile,
)

const mockedUpdateArtistProfile = vi.mocked(
  updateArtistProfile,
)

function renderArtistDashboard(ruta = '/dashboard/profile') {
  const queryClient = new QueryClient({
    defaultOptions: {
      queries: {
        retry: false,
      },
    },
  })

  return render(
    <QueryClientProvider client={queryClient}>
      <MemoryRouter initialEntries={[ruta]}>
        <ArtistDashboardPage />
      </MemoryRouter>
    </QueryClientProvider>,
  )
}

describe('ArtistDashboardPage', () => {
  beforeEach(() => {
    vi.clearAllMocks()

    localStorage.clear()

    useAuthStore.setState({
      isAuthenticated: true,
      accessToken: 'access-token',
      refreshToken: 'refresh-token',
      user: {
        id: '7',
        email: 'artist@test.com',
        first_name: 'Ana',
        last_name: 'Mora',
        role: 'artist',
        is_verified: true,
      },
    })
  })

  it('con perfil ofrece «Ver mi perfil público»; sin perfil no', async () => {
    mockedGetMyArtistProfile.mockResolvedValue({ id: '1', slug: 'ana', artistic_name: 'Ana' } as Awaited<
      ReturnType<typeof getMyArtistProfile>
    >)
    const { unmount } = renderArtistDashboard()
    expect(await screen.findByRole('link', { name: 'Ver mi perfil público' })).toHaveAttribute('href', '/artists/ana')
    unmount()

    mockedGetMyArtistProfile.mockResolvedValue(null)
    renderArtistDashboard()
    expect(await screen.findByLabelText(/nombre artístico/i)).toBeInTheDocument()
    expect(screen.queryByRole('link', { name: 'Ver mi perfil público' })).not.toBeInTheDocument()
  })

  it('creates an artist profile when no profile exists', async () => {
    const user = userEvent.setup()

    mockedGetMyArtistProfile.mockResolvedValue(null)

    mockedCreateArtistProfile.mockResolvedValueOnce(
      {} as Awaited<
        ReturnType<typeof createArtistProfile>
      >,
    )

    renderArtistDashboard()

    const nameInput =
      await screen.findByLabelText(
        /nombre artístico/i,
      )

    fireEvent.change(nameInput, { target: { value: '  Ana del Sur  ' } })

    fireEvent.change(screen.getByLabelText(/ciudad/i), { target: { value: ' Pasto ' } })

    await user.click(
      getButton(/guardar perfil/i),
    )

    await waitFor(() => {
      expect(
        mockedCreateArtistProfile,
      ).toHaveBeenCalledWith(
        expect.objectContaining({
          artistic_name: 'Ana del Sur',
          city: 'Pasto',
        }),
      )
    })
  })

  it('con #datos-de-pago (menú de la cuenta, #512) baja a esa sección cuando el perfil ya cargó', async () => {
    const bajar = vi.fn()
    Element.prototype.scrollIntoView = bajar
    mockedGetMyArtistProfile.mockResolvedValue({ id: '1', slug: 'ana', artistic_name: 'Ana' } as Awaited<
      ReturnType<typeof getMyArtistProfile>
    >)
    renderArtistDashboard('/dashboard/profile#datos-de-pago')
    await waitFor(() => expect(bajar).toHaveBeenCalledWith({ block: 'start' }))
    expect(bajar.mock.contexts[0]).toHaveAttribute('id', 'datos-de-pago')
  })

  it('sin perfil no hay sección de datos de pago a la cual bajar', async () => {
    const bajar = vi.fn()
    Element.prototype.scrollIntoView = bajar
    mockedGetMyArtistProfile.mockResolvedValue(null)
    renderArtistDashboard('/dashboard/profile#datos-de-pago')
    expect(await screen.findByLabelText(/biografía/i)).toBeInTheDocument()
    expect(bajar).not.toHaveBeenCalled()
  })

  it('updates an existing artist profile by slug', async () => {
    const user = userEvent.setup()

    mockedGetMyArtistProfile.mockResolvedValue(
      {
        id: '1',
        user_id: '7',
        slug: 'ana-del-sur',
        artistic_name: 'Ana del Sur',
        bio: '',
        trajectory: '',
        discipline: 'Música',
        city: 'Pasto',
        profile_type: 'INDIVIDUAL', contact: null, services: [], members: [], is_endorsed: false, endorsed_at: null,
        followers_count: 0,
        is_public: true,
        created_at: '',
        updated_at: '',
      },
    )

    mockedUpdateArtistProfile.mockResolvedValueOnce(
      {} as Awaited<
        ReturnType<typeof updateArtistProfile>
      >,
    )

    renderArtistDashboard()

    const bioInput =
      await screen.findByLabelText(
        /biografía/i,
      )

    fireEvent.change(bioInput, { target: { value: 'Cantante nariñense' } })

    await user.click(
      getButton(/guardar perfil/i),
    )

    await waitFor(() => {
      expect(
        mockedUpdateArtistProfile,
      ).toHaveBeenCalledWith(
        'ana-del-sur',
        expect.objectContaining({
          artistic_name: 'Ana del Sur',
          bio: 'Cantante nariñense',
        }),
      )
    })
  })
})