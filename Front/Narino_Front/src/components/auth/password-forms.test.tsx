import { describe, it, expect, vi, beforeEach } from 'vitest'
import { fireEvent, screen, waitFor } from '@testing-library/react'
import { toast } from 'sonner'

import { confirmPasswordReset, requestPasswordReset } from '@/api/auth.api'
import { ForgotPasswordForm } from '@/components/auth/forgot-password-form'
import { ResetPasswordForm } from '@/components/auth/reset-password-form'
import { renderWithProviders } from '@/test/render'

vi.mock('@/api/auth.api', () => ({ requestPasswordReset: vi.fn(), confirmPasswordReset: vi.fn() }))
vi.mock('sonner', () => ({ toast: { error: vi.fn(), success: vi.fn() } }))

const mockedRequest = vi.mocked(requestPasswordReset)
const mockedConfirm = vi.mocked(confirmPasswordReset)

describe('ForgotPasswordForm', () => {
  beforeEach(() => vi.clearAllMocks())

  it('valida el email y no envía si es inválido', async () => {
    renderWithProviders(<ForgotPasswordForm />)
    fireEvent.change(screen.getByLabelText('Correo electrónico'), { target: { value: 'no-es-correo' } })
    fireEvent.submit(screen.getByRole('form', { name: 'Formulario de recuperación de contraseña' }))
    expect(await screen.findByText('Ingresa un email válido.')).toBeInTheDocument()
    expect(mockedRequest).not.toHaveBeenCalled()
  })

  it('envía la solicitud, avisa con el mensaje del servidor y limpia el campo', async () => {
    mockedRequest.mockResolvedValue({ message: 'Revisa tu correo' })
    renderWithProviders(<ForgotPasswordForm />)
    fireEvent.change(screen.getByLabelText('Correo electrónico'), { target: { value: 'ana@test.com' } })
    fireEvent.click(screen.getByLabelText('Enviar solicitud'))
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Solicitud enviada.', { description: 'Revisa tu correo' }))
    expect(mockedRequest.mock.calls[0][0]).toBe('ana@test.com')
    await waitFor(() => expect(screen.getByLabelText('Correo electrónico')).toHaveValue(''))
  })

  it('muestra "Enviando…" mientras espera y avisa si falla', async () => {
    let reject!: (e: Error) => void
    mockedRequest.mockReturnValueOnce(new Promise((_, r) => { reject = r }))
    renderWithProviders(<ForgotPasswordForm />)
    fireEvent.change(screen.getByLabelText('Correo electrónico'), { target: { value: 'ana@test.com' } })
    fireEvent.click(screen.getByLabelText('Enviar solicitud'))
    expect(await screen.findByLabelText('Enviar solicitud')).toHaveTextContent('Enviando…')
    reject(new Error('Servidor caído'))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('Servidor caído'))
  })
})

describe('ResetPasswordForm', () => {
  beforeEach(() => vi.clearAllMocks())

  function renderForm(codigoDelEnlace?: string) {
    return renderWithProviders(<ResetPasswordForm codigoDelEnlace={codigoDelEnlace} />, {
      route: '/reset-password',
      path: '/reset-password',
    })
  }

  it('con el código del enlace no muestra el campo y lo envía igual', async () => {
    mockedConfirm.mockResolvedValue({ message: 'Listo' })
    renderForm('abcdefghijk')
    expect(screen.queryByLabelText('Código del correo')).not.toBeInTheDocument()
    expect(document.body.textContent).not.toMatch(/token/i)
    // La regla de la contraseña se ve antes de escribir, con el mismo texto del servidor
    expect(screen.getByText('La contraseña debe tener entre 8 y 128 caracteres.')).toBeInTheDocument()
    fireEvent.change(screen.getByLabelText('Nueva contraseña'), { target: { value: 'password1' } })
    fireEvent.change(screen.getByLabelText('Confirmar contraseña'), { target: { value: 'password1' } })
    fireEvent.click(screen.getByLabelText('Actualizar contraseña'))
    await waitFor(() => expect(mockedConfirm).toHaveBeenCalledWith('abcdefghijk', 'password1'))
  })

  it('sin enlace, el código se escribe en «Código del correo», sin autocompletar', () => {
    renderForm()
    const codigo = screen.getByLabelText('Código del correo')
    expect(codigo).toHaveAttribute('autocomplete', 'off')
    expect(codigo).toHaveValue('')
  })

  it('valida el código, la longitud de la contraseña y que coincidan', async () => {
    renderForm()
    fireEvent.change(screen.getByLabelText('Código del correo'), { target: { value: 'corto' } })
    fireEvent.change(screen.getByLabelText('Nueva contraseña'), { target: { value: '123' } })
    fireEvent.change(screen.getByLabelText('Confirmar contraseña'), { target: { value: '' } })
    fireEvent.submit(screen.getByRole('form', { name: 'Formulario para restablecer contraseña' }))
    expect(await screen.findByText('Escribe el código que te llegó al correo.')).toBeInTheDocument()
    expect(screen.getByText('La contraseña debe tener entre 8 y 128 caracteres.')).toBeInTheDocument()
    expect(screen.getByText('Confirma tu contraseña.')).toBeInTheDocument()

    fireEvent.change(screen.getByLabelText('Código del correo'), { target: { value: 'codigolargo123' } })
    fireEvent.change(screen.getByLabelText('Nueva contraseña'), { target: { value: 'password1' } })
    fireEvent.change(screen.getByLabelText('Confirmar contraseña'), { target: { value: 'password2' } })
    fireEvent.submit(screen.getByRole('form', { name: 'Formulario para restablecer contraseña' }))
    expect(await screen.findByText('Las contraseñas no coinciden.')).toBeInTheDocument()
    expect(mockedConfirm).not.toHaveBeenCalled()
  })

  it('restablece la contraseña, avisa y lleva al login', async () => {
    mockedConfirm.mockResolvedValue({ message: 'Listo' })
    renderForm('tokenlargo123')
    fireEvent.change(screen.getByLabelText('Nueva contraseña'), { target: { value: 'password1' } })
    fireEvent.change(screen.getByLabelText('Confirmar contraseña'), { target: { value: 'password1' } })
    fireEvent.click(screen.getByLabelText('Actualizar contraseña'))
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Contraseña actualizada.', { description: 'Listo' }))
    expect(mockedConfirm.mock.calls[0]).toEqual(['tokenlargo123', 'password1'])
    await waitFor(() => expect(screen.getByTestId('location').textContent).toBe('/login'))
  })

  it('si el servidor rechaza el código avisa y no navega', async () => {
    mockedConfirm.mockRejectedValue(new Error('El enlace o el código no es válido o ya venció. Pide uno nuevo.'))
    renderForm('tokenlargo123')
    fireEvent.change(screen.getByLabelText('Nueva contraseña'), { target: { value: 'password1' } })
    fireEvent.change(screen.getByLabelText('Confirmar contraseña'), { target: { value: 'password1' } })
    fireEvent.click(screen.getByLabelText('Actualizar contraseña'))
    await waitFor(() =>
      expect(toast.error).toHaveBeenCalledWith('El enlace o el código no es válido o ya venció. Pide uno nuevo.'),
    )
    expect(screen.getByTestId('location')).toHaveTextContent('/reset-password')
  })
})

describe('ResetPasswordForm: envío en curso', () => {
  beforeEach(() => vi.clearAllMocks())

  it('mientras espera al servidor el botón dice "Actualizando…" y queda deshabilitado', async () => {
    mockedConfirm.mockReturnValue(new Promise(() => {}))
    renderWithProviders(<ResetPasswordForm codigoDelEnlace="tokenlargo123" />, {
      route: '/reset-password',
      path: '/reset-password',
    })
    fireEvent.change(screen.getByLabelText('Nueva contraseña'), { target: { value: 'password1' } })
    fireEvent.change(screen.getByLabelText('Confirmar contraseña'), { target: { value: 'password1' } })
    fireEvent.click(screen.getByLabelText('Actualizar contraseña'))
    await waitFor(() => expect(screen.getByLabelText('Actualizar contraseña')).toHaveTextContent('Actualizando…'))
    expect(screen.getByLabelText('Actualizar contraseña')).toBeDisabled()
    expect(mockedConfirm).toHaveBeenCalledWith('tokenlargo123', 'password1')
  })
})