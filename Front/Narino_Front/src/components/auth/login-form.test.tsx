import { describe, it, expect, beforeEach, vi } from 'vitest'
import { QueryClient, QueryClientProvider } from '@tanstack/react-query'
import { fireEvent, render, screen, waitFor } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { MemoryRouter, Route, Routes } from 'react-router-dom'

import { AxiosError, type AxiosResponse } from 'axios'

import { login, resendVerification } from '@/api/auth.api'
import { createArtistProfile } from '@/api/artists.api'
import { LoginForm } from '@/components/auth/login-form'
import { useAuthStore } from '@/store/authStore'
import { renderWithProviders } from '@/test/render'
import { setPendingArtistProfile } from '@/utils/pendingArtistProfile'
import { getButton } from '@/test/queries'

vi.mock('@/api/auth.api', () => ({
  login: vi.fn(),
  resendVerification: vi.fn(),
}))

vi.mock('@/api/artists.api', () => ({
  createArtistProfile: vi.fn(),
}))

vi.mock('sonner', () => ({
  toast: {
    error: vi.fn(),
    message: vi.fn(),
    success: vi.fn(),
  },
}))

const mockedLogin = vi.mocked(login)
const mockedResend = vi.mocked(resendVerification)
const mockedCreateArtistProfile = vi.mocked(createArtistProfile)

function renderLoginForm() {
  const queryClient = new QueryClient()

  return render(
    <QueryClientProvider client={queryClient}>
      <MemoryRouter initialEntries={['/login']}>
        <Routes>
          <Route path="/login" element={<LoginForm />} />
          <Route
            path="/dashboard/profile"
            element={<div>Artist dashboard</div>}
          />
          <Route
            path="/marketplace"
            element={<div>Marketplace</div>}
          />
        </Routes>
      </MemoryRouter>
    </QueryClientProvider>,
  )
}

describe('LoginForm', () => {
  beforeEach(() => {
    vi.clearAllMocks()

    localStorage.clear()

    useAuthStore.setState({
      user: null,
      accessToken: null,
      refreshToken: null,
      isAuthenticated: false,
    })
  })

  it('validates required login fields', async () => {
    const user = userEvent.setup()

    renderLoginForm()

    await user.click(
      getButton('Iniciar sesión'),
    )

    expect(
      await screen.findByText(/email válido/i),
    ).toBeInTheDocument()

    expect(
      screen.getByText(/contraseña es obligatoria/i),
    ).toBeInTheDocument()
  })

  it('stores auth state and redirects by role after login', async () => {
    const user = userEvent.setup()

    mockedLogin.mockResolvedValueOnce({
      tokens: {
        access: 'access-token',
        refresh: 'refresh-token',
      },
      user: {
        id: '1',
        email: 'buyer@test.com',
        first_name: 'Bea',
        last_name: 'Rios',
        role: 'buyer',
        is_verified: true,
      },
    })

    renderLoginForm()

    fireEvent.change(screen.getByLabelText('Correo electrónico'), { target: { value: 'buyer@test.com' } })

    fireEvent.change(screen.getByLabelText(/contraseña/i), { target: { value: 'secret' } })

    await user.click(
      getButton('Iniciar sesión'),
    )

    await waitFor(() => {
      expect(
        screen.getByText('Marketplace'),
      ).toBeInTheDocument()
    })

    expect(useAuthStore.getState()).toMatchObject({
      accessToken: 'access-token',
      isAuthenticated: true,
      user: {
        role: 'buyer',
        is_verified: true,
      },
    })
  })

  it('creates a pending artist profile after artist login', async () => {
    const user = userEvent.setup()

    setPendingArtistProfile({
      artistic_name: 'La Montaña',
      city: 'Pasto',
    })

    mockedLogin.mockResolvedValueOnce({
      tokens: {
        access: 'access-token',
        refresh: 'refresh-token',
      },
      user: {
        id: '2',
        email: 'artist@test.com',
        first_name: 'Ana',
        last_name: 'Mora',
        role: 'artist',
        is_verified: true,
      },
    })

    mockedCreateArtistProfile.mockResolvedValueOnce(
      {} as Awaited<ReturnType<typeof createArtistProfile>>,
    )

    renderWithProviders(<LoginForm />, { route: '/login', path: '/login' })

    fireEvent.change(screen.getByLabelText('Correo electrónico'), { target: { value: 'artist@test.com' } })

    fireEvent.change(screen.getByLabelText(/contraseña/i), { target: { value: 'secret' } })

    await user.click(
      getButton('Iniciar sesión'),
    )

    await waitFor(() => {
      expect(mockedCreateArtistProfile).toHaveBeenCalledWith({
        artistic_name: 'La Montaña',
        city: 'Pasto',
      })
    })

    expect(
      localStorage.getItem(
        'narino_cultura_pending_artist_profile',
      ),
    ).toBeNull()
    await waitFor(() => expect(screen.getByTestId('location').textContent).toBe('/dashboard'))
  })

  it('si el correo no está verificado ofrece reenviar el enlace a ese correo', async () => {
    mockedLogin.mockRejectedValueOnce(
      new AxiosError('x', '400', undefined, undefined, {
        status: 400,
        data: { non_field_errors: ['Debe verificar su email antes de iniciar sesión.'] },
      } as AxiosResponse),
    )
    mockedResend.mockResolvedValueOnce({ message: 'Enviamos un nuevo enlace.' })
    renderLoginForm()

    fireEvent.change(screen.getByLabelText('Correo electrónico'), { target: { value: 'ana@test.com' } })
    fireEvent.change(screen.getByLabelText(/contraseña/i), { target: { value: 'secreta123' } })
    fireEvent.click(getButton('Iniciar sesión'))

    expect(await screen.findByText(/tu correo aún no está verificado/i)).toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: 'Reenviar correo de verificación' }))
    await waitFor(() => expect(mockedResend).toHaveBeenCalledWith('ana@test.com'))
  })

  it('con otro error de acceso no ofrece reenviar la verificación', async () => {
    mockedLogin.mockRejectedValueOnce(
      new AxiosError('x', '400', undefined, undefined, {
        status: 400,
        data: { non_field_errors: ['Credenciales inválidas.'] },
      } as AxiosResponse),
    )
    renderLoginForm()

    fireEvent.change(screen.getByLabelText('Correo electrónico'), { target: { value: 'ana@test.com' } })
    fireEvent.change(screen.getByLabelText(/contraseña/i), { target: { value: 'secreta123' } })
    fireEvent.click(getButton('Iniciar sesión'))

    await waitFor(() => expect(mockedLogin).toHaveBeenCalled())
    expect(screen.queryByRole('button', { name: 'Reenviar correo de verificación' })).not.toBeInTheDocument()
  })
})
