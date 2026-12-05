import { describe, it, expect, beforeEach, vi } from 'vitest'
import { QueryClient, QueryClientProvider } from '@tanstack/react-query'
import { fireEvent, render, screen, waitFor } from '@testing-library/react'
import { MemoryRouter, Route, Routes } from 'react-router-dom'
import { toast } from 'sonner'

import { register, resendVerification } from '@/api/auth.api'
import { RegisterForm } from '@/components/auth/register-form'

vi.mock('@/api/auth.api', () => ({
  register: vi.fn(),
  resendVerification: vi.fn(),
}))

vi.mock('sonner', () => ({
  toast: {
    error: vi.fn(),
    success: vi.fn(),
  },
}))

const mockedRegister = vi.mocked(register)
const mockedResend = vi.mocked(resendVerification)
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

    fireEvent.change(screen.getByLabelText('Correo electrónico'), { target: { value: 'artist@test.com' } })

    fireEvent.change(screen.getByLabelText(/^contraseña$/i), { target: { value: 'secret1234' } })

    fireEvent.change(screen.getByLabelText(/confirmar contraseña/i), { target: { value: 'secret1234' } })

    fireEvent.click(screen.getByRole('checkbox', { name: /Autorizo el tratamiento de mis datos/ }))
    fireEvent.click(screen.getByRole('checkbox', { name: /Acepto los Términos y condiciones/ }))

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

  it('maps buyer registration to backend role and shows the account-created screen', async () => {
    mockedRegister.mockResolvedValueOnce({
      message: 'Registro exitoso.',
    })

    renderRegisterForm()

    fireEvent.change(screen.getByLabelText(/nombre$/i), { target: { value: 'Bea' } })

    fireEvent.change(screen.getByLabelText(/apellido/i), { target: { value: 'Rios' } })

    fireEvent.change(screen.getByLabelText('Correo electrónico'), { target: { value: 'buyer@test.com' } })

    fireEvent.change(screen.getByLabelText(/^contraseña$/i), { target: { value: 'secret1234' } })

    fireEvent.change(screen.getByLabelText(/confirmar contraseña/i), { target: { value: 'secret1234' } })

    fireEvent.click(screen.getByRole('checkbox', { name: /Autorizo el tratamiento de mis datos/ }))
    fireEvent.click(screen.getByRole('checkbox', { name: /Acepto los Términos y condiciones/ }))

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
          accept_terms: true,
        }),
      )
    })

    expect(
      await screen.findByText('Cuenta creada'),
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

  it('pide las dos casillas, cada una con su mensaje, antes de registrar', async () => {
    renderRegisterForm()

    fireEvent.change(screen.getByLabelText(/nombre$/i), { target: { value: 'Bea' } })
    fireEvent.change(screen.getByLabelText(/apellido/i), { target: { value: 'Rios' } })
    fireEvent.change(screen.getByLabelText('Correo electrónico'), { target: { value: 'buyer@test.com' } })
    fireEvent.change(screen.getByLabelText(/^contraseña$/i), { target: { value: 'secret1234' } })
    fireEvent.change(screen.getByLabelText(/confirmar contraseña/i), { target: { value: 'secret1234' } })

    fireEvent.click(screen.getByRole('button', { name: /crear cuenta/i }))

    expect(
      await screen.findByText('Marca la casilla de la Política de privacidad para continuar.'),
    ).toBeInTheDocument()
    expect(screen.getByText('Marca la casilla de los Términos y condiciones para continuar.')).toBeInTheDocument()
    expect(mockedRegister).not.toHaveBeenCalled()
  })

  it('requires matching password confirmation', async () => {
    renderRegisterForm()

    fireEvent.change(screen.getByLabelText(/nombre$/i), { target: { value: 'Bea' } })
    fireEvent.change(screen.getByLabelText(/apellido/i), { target: { value: 'Rios' } })
    fireEvent.change(screen.getByLabelText('Correo electrónico'), { target: { value: 'buyer@test.com' } })
    fireEvent.change(screen.getByLabelText(/^contraseña$/i), { target: { value: 'secret1234' } })
    fireEvent.change(screen.getByLabelText(/confirmar contraseña/i), { target: { value: 'secret1235' } })
    fireEvent.click(screen.getByRole('checkbox', { name: /Autorizo el tratamiento de mis datos/ }))
    fireEvent.click(screen.getByRole('checkbox', { name: /Acepto los Términos y condiciones/ }))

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

  it('exige nombre y apellido de 2 caracteres como mínimo', async () => {
    renderRegisterForm()

    fireEvent.change(screen.getByLabelText(/nombre$/i), { target: { value: 'A' } })
    fireEvent.change(screen.getByLabelText(/apellido/i), { target: { value: ' ' } })
    fireEvent.click(screen.getByRole('button', { name: /crear cuenta/i }))

    expect(await screen.findByText('El nombre debe tener al menos 2 caracteres.')).toBeInTheDocument()
    expect(screen.getByText('El apellido debe tener al menos 2 caracteres.')).toBeInTheDocument()
    expect(mockedRegister).not.toHaveBeenCalled()
  })

  it('envía el teléfono (recortado) y, con la cuenta creada, ofrece reenviar la verificación', async () => {
    mockedRegister.mockResolvedValueOnce({
      message: 'Registro creado pero hubo un error al enviar el correo. Pide un enlace nuevo.',
    })
    mockedResend.mockResolvedValueOnce({ message: 'Enviamos un nuevo enlace.' })
    renderRegisterForm()

    fireEvent.change(screen.getByLabelText(/nombre$/i), { target: { value: 'Bea' } })
    fireEvent.change(screen.getByLabelText(/apellido/i), { target: { value: 'Rios' } })
    fireEvent.change(screen.getByLabelText('Correo electrónico'), { target: { value: 'buyer@test.com' } })
    fireEvent.change(screen.getByLabelText(/teléfono/i), { target: { value: ' 3001234567 ' } })
    fireEvent.change(screen.getByLabelText(/^contraseña$/i), { target: { value: 'una clave larga' } })
    fireEvent.change(screen.getByLabelText(/confirmar contraseña/i), { target: { value: 'una clave larga' } })
    fireEvent.click(screen.getByRole('checkbox', { name: /Autorizo el tratamiento de mis datos/ }))
    fireEvent.click(screen.getByRole('checkbox', { name: /Acepto los Términos y condiciones/ }))
    fireEvent.click(screen.getByRole('button', { name: /crear cuenta/i }))

    await waitFor(() => expect(mockedRegister).toHaveBeenCalledWith(expect.objectContaining({ phone: '3001234567' })))
    expect(await screen.findByText('Cuenta creada')).toBeInTheDocument()
    // Solo el mensaje del servidor: sin una frase fija que contradiga un fallo de envío
    expect(screen.getByRole('status')).toHaveTextContent(
      'Registro creado pero hubo un error al enviar el correo. Pide un enlace nuevo.',
    )
    expect(screen.queryByText(/Enviamos el enlace/)).not.toBeInTheDocument()
    expect(screen.getByRole('link', { name: 'Ir a iniciar sesión' })).toHaveAttribute('href', '/login')

    fireEvent.click(screen.getByRole('button', { name: 'Reenviar correo de verificación' }))
    await waitFor(() => expect(mockedResend).toHaveBeenCalledWith('buyer@test.com'))
    await waitFor(() => expect(mockedToast.success).toHaveBeenCalledWith('Enviamos un nuevo enlace.'))
  })

  it('valida el teléfono: opcional; si viene, con 7 a 15 dígitos, espacios, + y -', async () => {
    renderRegisterForm()
    const phone = screen.getByLabelText(/teléfono/i)
    const message = 'Escribe un teléfono válido (7 a 15 dígitos)'

    for (const bad of ['123456', 'abc1234567', '1'.repeat(16), '300#1234567', '-------']) {
      fireEvent.change(phone, { target: { value: bad } })
      fireEvent.click(screen.getByRole('button', { name: /crear cuenta/i }))
      expect(await screen.findByText(message)).toBeInTheDocument()
      expect(mockedRegister).not.toHaveBeenCalled()
    }

    for (const good of ['', '3001234567', '+57 300-123 4567', '1234567', '1'.repeat(15)]) {
      fireEvent.change(phone, { target: { value: good } })
      fireEvent.blur(phone)
      await waitFor(() => expect(screen.queryByText(message)).not.toBeInTheDocument())
    }
  })

  it('sin teléfono no envía el campo', async () => {
    mockedRegister.mockResolvedValueOnce({ message: 'ok' })
    renderRegisterForm()

    fireEvent.change(screen.getByLabelText(/nombre$/i), { target: { value: 'Bea' } })
    fireEvent.change(screen.getByLabelText(/apellido/i), { target: { value: 'Rios' } })
    fireEvent.change(screen.getByLabelText('Correo electrónico'), { target: { value: 'buyer@test.com' } })
    fireEvent.change(screen.getByLabelText(/^contraseña$/i), { target: { value: 'una clave larga' } })
    fireEvent.change(screen.getByLabelText(/confirmar contraseña/i), { target: { value: 'una clave larga' } })
    fireEvent.click(screen.getByRole('checkbox', { name: /Autorizo el tratamiento de mis datos/ }))
    fireEvent.click(screen.getByRole('checkbox', { name: /Acepto los Términos y condiciones/ }))
    fireEvent.click(screen.getByRole('button', { name: /crear cuenta/i }))

    await waitFor(() => expect(mockedRegister).toHaveBeenCalled())
    expect(mockedRegister.mock.calls[0][0].phone).toBeUndefined()
  })

  it('enlaza la política de privacidad pública y la abre en otra pestaña', () => {
    renderRegisterForm()

    const link = screen.getByRole('link', { name: /política de privacidad\s*\(se abre en otra pestaña\)/i })
    expect(link).toHaveAttribute('href', '/privacidad')
    expect(link).toHaveAttribute('target', '_blank')
    expect(link).toHaveAttribute('rel', 'noreferrer')
  })
})
