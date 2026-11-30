import { describe, it, expect, beforeEach, vi } from 'vitest'
import { fireEvent, render, screen, waitFor } from '@testing-library/react'
import { QueryClient, QueryClientProvider } from '@tanstack/react-query'
import { AxiosError, type AxiosResponse } from 'axios'
import { toast } from 'sonner'

import { changePassword } from '@/api/auth.api'
import { ChangePasswordSection } from '@/components/profile/change-password-section'
import { useAuthStore } from '@/store/authStore'

vi.mock('sonner', () => ({ toast: { success: vi.fn(), error: vi.fn() } }))
vi.mock('@/api/auth.api', () => ({ changePassword: vi.fn() }))

const mockedChange = vi.mocked(changePassword)

function apiError(data: Record<string, unknown>) {
  return new AxiosError('fail', 'ERR', undefined, undefined, { status: 400, data } as AxiosResponse)
}

function fill(current: string, next: string, confirm: string) {
  fireEvent.change(screen.getByLabelText('Contraseña actual'), { target: { value: current } })
  fireEvent.change(screen.getByLabelText('Nueva contraseña'), { target: { value: next } })
  fireEvent.change(screen.getByLabelText('Confirmar nueva contraseña'), { target: { value: confirm } })
  fireEvent.click(screen.getByRole('button', { name: 'Cambiar contraseña' }))
}

describe('ChangePasswordSection', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    useAuthStore.getState().setAuth(
      { id: 'u1', email: 'a@test.com', first_name: 'Ana', last_name: 'Mora', role: 'buyer' } as never,
      'access',
      'refresh',
    )
    render(
      <QueryClientProvider client={new QueryClient({ defaultOptions: { mutations: { retry: false } } })}>
        <ChangePasswordSection />
      </QueryClientProvider>,
    )
  })

  it('valida los campos antes de llamar al servidor', async () => {
    fill('', '123', 'abc')
    expect(await screen.findByText('Ingresa tu contraseña actual.')).toBeInTheDocument()
    expect(screen.getAllByText('La contraseña debe tener entre 8 y 14 caracteres.').length).toBeGreaterThan(0)
    expect(screen.getByText('Las contraseñas no coinciden.')).toBeInTheDocument()
    expect(mockedChange).not.toHaveBeenCalled()
  })

  it('muestra la ayuda de formato mientras no hay error', () => {
    expect(screen.getByText('Entre mayúsculas, minúsculas y caracteres . , &')).toBeInTheDocument()
  })

  it('cambia la contraseña, limpia el formulario y conserva la sesión', async () => {
    mockedChange.mockResolvedValue({ message: 'ok', access: 'access-2', refresh: 'refresh-2' })
    fill('Vieja1234', 'Nueva1234', 'Nueva1234')
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Contraseña actualizada correctamente.'))
    expect(mockedChange).toHaveBeenCalledWith('Vieja1234', 'Nueva1234')
    await waitFor(() => expect(screen.getByLabelText('Contraseña actual')).toHaveValue(''))
    expect(screen.getByLabelText('Nueva contraseña')).toHaveValue('')
    expect(useAuthStore.getState().isAuthenticated).toBe(true)
  })

  it('guarda los tokens nuevos: los anteriores dejaron de valer al cambiar la contraseña', async () => {
    mockedChange.mockResolvedValue({ message: 'ok', access: 'access-2', refresh: 'refresh-2' })
    fill('Vieja1234', 'Nueva1234', 'Nueva1234')
    await waitFor(() => expect(toast.success).toHaveBeenCalled())
    expect(useAuthStore.getState().accessToken).toBe('access-2')
    expect(useAuthStore.getState().refreshToken).toBe('refresh-2')
    expect(localStorage.getItem('access_token')).toBe('access-2')
    expect(localStorage.getItem('refresh_token')).toBe('refresh-2')
  })

  it('si el cambio falla no toca los tokens de la sesión', async () => {
    mockedChange.mockRejectedValue(apiError({ detail: 'La contrasena actual no es correcta.' }))
    fill('Mala12345', 'Nueva1234', 'Nueva1234')
    await waitFor(() => expect(toast.error).toHaveBeenCalled())
    expect(useAuthStore.getState().accessToken).toBe('access')
    expect(useAuthStore.getState().refreshToken).toBe('refresh')
  })

  it('muestra el mensaje del servidor si la contraseña actual es incorrecta', async () => {
    mockedChange.mockRejectedValue(apiError({ detail: 'La contrasena actual no es correcta.' }))
    fill('Mala12345', 'Nueva1234', 'Nueva1234')
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('La contrasena actual no es correcta.'))
    expect(screen.getByLabelText('Contraseña actual')).toHaveValue('Mala12345')
  })

  it('mientras guarda deshabilita el botón y muestra el progreso', async () => {
    let resolve!: (v: { message: string; access: string; refresh: string }) => void
    mockedChange.mockReturnValue(new Promise((r) => (resolve = r)))
    fill('Vieja1234', 'Nueva1234', 'Nueva1234')
    const busy = await screen.findByRole('button', { name: 'Actualizando…' })
    expect(busy).toBeDisabled()
    resolve({ message: 'ok', access: 'a', refresh: 'r' })
    expect(await screen.findByRole('button', { name: 'Cambiar contraseña' })).toBeEnabled()
  })
})
