import { describe, it, expect, beforeEach, vi } from 'vitest'
import { QueryClient, QueryClientProvider } from '@tanstack/react-query'
import { fireEvent, render, screen, waitFor } from '@testing-library/react'
import { MemoryRouter, Route, Routes } from 'react-router-dom'
import { toast } from 'sonner'

import { register } from '@/api/auth.api'
import { RegisterForm } from '@/components/auth/register-form'

vi.mock('@/api/auth.api', () => ({
  register: vi.fn(),
}))

vi.mock('sonner', () => ({
  toast: {
    error: vi.fn(),
    success: vi.fn(),
  },
}))

const mockedRegister = vi.mocked(register)
const mockedToast = vi.mocked(toast)

function renderRegisterForm() {
  const queryClient = new QueryClient()

  return render(
    <QueryClientProvider client={queryClient}>
      <MemoryRouter initialEntries={['/register']}>
        <Routes>
          <Route
            path="/register"
            element={<RegisterForm />}
          />

          <Route
            path="/login"
            element={<div>Login page</div>}
          />
        </Routes>
      </MemoryRouter>
    </QueryClientProvider>,
  )
}

describe('RegisterForm', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    localStorage.clear()
  })

  it('requires artist-specific fields when role is artist', async () => {
    renderRegisterForm()

    fireEvent.change(screen.getByLabelText(/nombre$/i), { target: { value: 'Ana' } })

    fireEvent.change(screen.getByLabelText(/apellido/i), { target: { value: 'Mora' } })

    fireEvent.change(screen.getByLabelText(/correo electrónico/i), { target: { value: 'artist@test.com' } })

    fireEvent.change(screen.getByLabelText(/^contraseña$/i), { target: { value: 'secret1234' } })

    fireEvent.change(screen.getByLabelText(/confirmar contraseña/i), { target: { value: 'secret1234' } })

    fireEvent.click(screen.getByLabelText(/acepto los términos/i))

    fireEvent.change(screen.getByLabelText(/tipo de usuario/i), { target: { value: 'artist' } })

    fireEvent.click(screen.getByRole('button', {
        name: /crear cuenta/i,
      }))

    expect(
      await screen.findByText(
        /nombre artístico es obligatorio/i,
      ),
    ).toBeInTheDocument()

    expect(
      screen.getByText(/ciudad es obligatoria/i),
    ).toBeInTheDocument()

    expect(mockedRegister).not.toHaveBeenCalled()
  })

  it('maps buyer registration to backend role and redirects to login', async () => {
    mockedRegister.mockResolvedValueOnce({
      message: 'Registro exitoso.',
    })

    renderRegisterForm()

    fireEvent.change(screen.getByLabelText(/nombre$/i), { target: { value: 'Bea' } })

    fireEvent.change(screen.getByLabelText(/apellido/i), { target: { value: 'Rios' } })

    fireEvent.change(screen.getByLabelText(/correo electrónico/i), { target: { value: 'buyer@test.com' } })

    fireEvent.change(screen.getByLabelText(/^contraseña$/i), { target: { value: 'secret1234' } })

    fireEvent.change(screen.getByLabelText(/confirmar contraseña/i), { target: { value: 'secret1234' } })

    fireEvent.click(screen.getByLabelText(/acepto los términos/i))

    fireEvent.click(screen.getByRole('button', {
        name: /crear cuenta/i,
      }))

    await waitFor(() => {
      expect(mockedRegister).toHaveBeenCalledWith(
        expect.objectContaining({
          email: 'buyer@test.com',
          first_name: 'Bea',
          last_name: 'Rios',
          role: 'COMPRADOR',
          accept_privacy_policy: true,
        }),
      )
    })

    expect(
      await screen.findByText('Login page'),
    ).toBeInTheDocument()
  })

  it('shows the password length rule (8 to 128) and no composition hint', () => {
    renderRegisterForm()

    expect(screen.getByText('La contraseña debe tener entre 8 y 128 caracteres.')).toBeInTheDocument()
    expect(screen.queryByText(/mayúsculas, minúsculas/i)).not.toBeInTheDocument()
  })

  it('shows the length error under the password field when it is too short', async () => {
    renderRegisterForm()

    fireEvent.change(screen.getByLabelText(/^contraseña$/i), { target: { value: 'corta' } })
    fireEvent.blur(screen.getByLabelText(/^contraseña$/i))

    expect(await screen.findByText('La contraseña debe tener entre 8 y 128 caracteres.')).toHaveClass('text-error')
  })

  it('requires accepting terms before registering', async () => {
    renderRegisterForm()

    fireEvent.change(screen.getByLabelText(/nombre$/i), { target: { value: 'Bea' } })
    fireEvent.change(screen.getByLabelText(/apellido/i), { target: { value: 'Rios' } })
    fireEvent.change(screen.getByLabelText(/correo electrónico/i), { target: { value: 'buyer@test.com' } })
    fireEvent.change(screen.getByLabelText(/^contraseña$/i), { target: { value: 'secret1234' } })
    fireEvent.change(screen.getByLabelText(/confirmar contraseña/i), { target: { value: 'secret1234' } })

    fireEvent.click(screen.getByRole('button', { name: /crear cuenta/i }))

    expect(
      await screen.findByText(/debes aceptar los términos/i),
    ).toBeInTheDocument()
    expect(mockedRegister).not.toHaveBeenCalled()
  })

  it('requires matching password confirmation', async () => {
    renderRegisterForm()

    fireEvent.change(screen.getByLabelText(/nombre$/i), { target: { value: 'Bea' } })
    fireEvent.change(screen.getByLabelText(/apellido/i), { target: { value: 'Rios' } })
    fireEvent.change(screen.getByLabelText(/correo electrónico/i), { target: { value: 'buyer@test.com' } })
    fireEvent.change(screen.getByLabelText(/^contraseña$/i), { target: { value: 'secret1234' } })
    fireEvent.change(screen.getByLabelText(/confirmar contraseña/i), { target: { value: 'secret1235' } })
    fireEvent.click(screen.getByLabelText(/acepto los términos/i))

    fireEvent.click(screen.getByRole('button', { name: /crear cuenta/i }))

    await waitFor(() => {
      expect(screen.getAllByText(/las contraseñas no coinciden/i).length).toBeGreaterThan(0)
    })
    expect(screen.getByRole('alert')).toHaveClass('text-tomate')
    expect(mockedToast.error).toHaveBeenCalledWith('Las contraseñas no coinciden.')
    expect(mockedRegister).not.toHaveBeenCalled()
  })

  it('limits password fields to 128 characters', () => {
    renderRegisterForm()

    expect(screen.getByLabelText(/^contraseña$/i)).toHaveAttribute('maxlength', '128')
    expect(screen.getByLabelText(/confirmar contraseña/i)).toHaveAttribute('maxlength', '128')
  })

  it('enlaza la política de privacidad pública y la abre en otra pestaña', () => {
    renderRegisterForm()

    const link = screen.getByRole('link', { name: /política de privacidad\s*\(se abre en otra pestaña\)/i })
    expect(link).toHaveAttribute('href', '/privacidad')
    expect(link).toHaveAttribute('target', '_blank')
    expect(link).toHaveAttribute('rel', 'noreferrer')
  })
})
