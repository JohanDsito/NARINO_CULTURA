import { describe, it, expect, beforeEach, vi } from 'vitest'
import { render, screen, waitFor } from '@testing-library/react'
import { MemoryRouter, Route, Routes } from 'react-router-dom'

import { verifyEmail } from '@/api/auth.api'
import VerifyEmailPage from '@/pages/auth/VerifyEmailPage'

vi.mock('@/api/auth.api', () => ({
  verifyEmail: vi.fn(),
}))

const mockedVerifyEmail = vi.mocked(
  verifyEmail,
)

function renderVerifyEmailPage(route: string) {
  return render(
    <MemoryRouter initialEntries={[route]}>
      <Routes>
        <Route
          path="/verify-email"
          element={<VerifyEmailPage />}
        />
      </Routes>
    </MemoryRouter>,
  )
}

describe('VerifyEmailPage', () => {
  beforeEach(() => {
    vi.clearAllMocks()
  })

  it('shows an error when token is missing', () => {
    renderVerifyEmailPage('/verify-email')

    // Un solo título: el h1 de la tarjeta, como en el login
    expect(screen.getByRole('heading', { level: 1 })).toHaveTextContent('No fue posible verificar el correo')
    expect(screen.getByRole('link', { name: 'Ir a iniciar sesión' })).toHaveAttribute('href', '/login')
    expect(screen.getByRole('link', { name: 'Volver al inicio' })).toHaveAttribute('href', '/')

    expect(
      screen.getAllByText(
        'No fue posible verificar el correo',
      ).length,
    ).toBeGreaterThan(0)

    expect(
      screen.getByText(
        'No se encontró el enlace de verificación.',
      ),
    ).toBeInTheDocument()

    expect(
      mockedVerifyEmail,
    ).not.toHaveBeenCalled()
  })

  it('verifies the email when token is present', async () => {
    mockedVerifyEmail.mockResolvedValueOnce({
      message:
        'Email verificado correctamente.',
    })

    renderVerifyEmailPage(
      '/verify-email?token=abc123',
    )

    expect(
      mockedVerifyEmail,
    ).toHaveBeenCalledWith('abc123')

    await waitFor(() => {
      expect(
        screen.getAllByText(
          'Correo verificado',
        ).length,
      ).toBeGreaterThan(0)
    })

    expect(
      screen.getByText(
        'Email verificado correctamente.',
      ),
    ).toBeInTheDocument()
    expect(screen.getByText(/Si te registraste en la app del celular, ábrela e inicia sesión/)).toBeInTheDocument()
  })

  it('shows API errors', async () => {
    mockedVerifyEmail.mockRejectedValueOnce({
      isAxiosError: true,
      response: {
        data: {
          detail:
            'Token inválido o expirado.',
        },
      },
    })

    renderVerifyEmailPage(
      '/verify-email?token=bad',
    )

    await waitFor(() => {
      expect(
        screen.getAllByText(
          'No fue posible verificar el correo',
        ).length,
      ).toBeGreaterThan(0)
    })

    expect(
      screen.getByText(
        'Token inválido o expirado.',
      ),
    ).toBeInTheDocument()
  })
})