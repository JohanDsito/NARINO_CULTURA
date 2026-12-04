import { describe, it, expect, beforeEach, vi } from 'vitest'
import { QueryClient, QueryClientProvider } from '@tanstack/react-query'
import { fireEvent, render, screen, waitFor } from '@testing-library/react'
import { AxiosError, type AxiosResponse } from 'axios'
import { MemoryRouter, Route, Routes } from 'react-router-dom'

import { deleteAccount } from '@/api/auth.api'
import { DeleteAccountSection } from '@/components/profile/delete-account-section'
import { useAuthStore } from '@/store/authStore'
import { getButton } from '@/test/queries'

const toastSuccess = vi.hoisted(() => vi.fn())
vi.mock('sonner', () => ({ toast: { success: toastSuccess, error: vi.fn() } }))
vi.mock('@/api/auth.api', () => ({ deleteAccount: vi.fn() }))

const mockedDelete = vi.mocked(deleteAccount)

function apiError(status: number, data: Record<string, unknown>) {
  return new AxiosError('fail', 'ERR', undefined, undefined, {
    status,
    data,
  } as AxiosResponse)
}

function renderSection() {
  const queryClient = new QueryClient({ defaultOptions: { queries: { retry: false } } })
  return render(
    <QueryClientProvider client={queryClient}>
      <MemoryRouter initialEntries={['/profile']}>
        <Routes>
          <Route path="/profile" element={<DeleteAccountSection />} />
          <Route path="/" element={<p>Inicio</p>} />
        </Routes>
      </MemoryRouter>
    </QueryClientProvider>,
  )
}

function openDialog() {
  fireEvent.click(getButton('Eliminar mi cuenta'))
}

describe('DeleteAccountSection', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    useAuthStore.getState().setAuth(
      { id: 'u1', email: 'a@test.com', first_name: 'Ana', last_name: 'Mora', role: 'buyer' } as never,
      'access',
      'refresh',
    )
  })

  it('muestra la zona de peligro y explica qué se borra y qué se conserva', () => {
    renderSection()
    expect(screen.getByText('Zona de peligro')).toBeInTheDocument()
    openDialog()
    const dialog = screen.getByRole('alertdialog')
    expect(dialog).toHaveTextContent('Se elimina:')
    expect(dialog).toHaveTextContent('Se conserva:')
  })

  it('no permite confirmar sin contraseña', () => {
    renderSection()
    openDialog()
    expect(getButton('Eliminar definitivamente')).toBeDisabled()
  })

  it('enfoca la contraseña al abrir y no pierde el foco al escribir', () => {
    renderSection()
    openDialog()
    const input = screen.getByLabelText('Confirma con tu contraseña')
    expect(input).toHaveFocus()
    fireEvent.change(input, { target: { value: 'Sec' } })
    fireEvent.change(input, { target: { value: 'Secreta' } })
    expect(input).toHaveFocus()
  })

  it('Escape cierra el diálogo, Tab no sale de él y el foco vuelve al botón que lo abrió', () => {
    renderSection()
    // En el navegador el clic enfoca el botón; fireEvent.click no, así que se enfoca a mano
    const opener = getButton('Eliminar mi cuenta')
    opener.focus()
    openDialog()
    const input = screen.getByLabelText('Confirma con tu contraseña')
    fireEvent.change(input, { target: { value: 'x' } })
    const confirm = getButton('Eliminar definitivamente')
    confirm.focus()
    fireEvent.keyDown(document, { key: 'Tab' })
    expect(input).toHaveFocus()
    fireEvent.keyDown(document, { key: 'Tab', shiftKey: true })
    expect(confirm).toHaveFocus()

    fireEvent.keyDown(document, { key: 'Escape' })
    expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument()
    expect(opener).toHaveFocus()
  })

  it('cancelar cierra el diálogo sin llamar al backend', () => {
    renderSection()
    openDialog()
    fireEvent.change(screen.getByLabelText('Confirma con tu contraseña'), { target: { value: 'x' } })
    fireEvent.click(getButton('Cancelar'))
    expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument()
    expect(mockedDelete).not.toHaveBeenCalled()
  })

  it('con éxito cierra sesión, avisa y lleva al inicio', async () => {
    mockedDelete.mockResolvedValueOnce(undefined)
    renderSection()
    openDialog()
    fireEvent.change(screen.getByLabelText('Confirma con tu contraseña'), { target: { value: 'Secreta123' } })
    fireEvent.click(getButton('Eliminar definitivamente'))

    expect(await screen.findByText('Inicio')).toBeInTheDocument()
    expect(mockedDelete).toHaveBeenCalledWith('Secreta123')
    expect(useAuthStore.getState().isAuthenticated).toBe(false)
    expect(useAuthStore.getState().user).toBeNull()
    expect(toastSuccess).toHaveBeenCalled()
  })

  it('muestra el error de contraseña incorrecta y mantiene la sesión', async () => {
    mockedDelete.mockRejectedValueOnce(apiError(400, { detail: 'La contraseña no es correcta.' }))
    renderSection()
    openDialog()
    fireEvent.change(screen.getByLabelText('Confirma con tu contraseña'), { target: { value: 'mala' } })
    fireEvent.click(getButton('Eliminar definitivamente'))

    expect(await screen.findByRole('alert')).toHaveTextContent('La contraseña no es correcta.')
    expect(useAuthStore.getState().isAuthenticated).toBe(true)
  })

  it('explica qué se conserva de las órdenes y no habla de desactivar la cuenta', () => {
    renderSection()
    openDialog()

    expect(screen.getByText(/hasta 10 años/)).toBeInTheDocument()
    expect(screen.queryByText(/desactivarla/)).not.toBeInTheDocument()
  })

  it('si una obra tuya se está pagando, muestra el aviso temporal y mantiene la sesión', async () => {
    mockedDelete.mockRejectedValueOnce(apiError(409, { detail: 'Hay un pago en curso por una de las obras: no se puede eliminar todavía. Intenta de nuevo en unas horas.', code: 'payment_in_progress' }))
    renderSection()
    openDialog()
    fireEvent.change(screen.getByLabelText('Confirma con tu contraseña'), { target: { value: 'Secreta123' } })
    fireEvent.click(getButton('Eliminar definitivamente'))

    await waitFor(() => expect(screen.getByRole('alert')).toHaveTextContent('Intenta de nuevo en unas horas'))
    expect(screen.getByRole('alertdialog')).toBeInTheDocument()
    expect(useAuthStore.getState().isAuthenticated).toBe(true)
  })

  it('V-0035: el único administrador ve el aviso del servidor y mantiene la sesión', async () => {
    mockedDelete.mockRejectedValueOnce(
      apiError(409, { detail: 'Eres el único administrador: crea otro antes de eliminar tu cuenta.', code: 'last_admin' }),
    )
    renderSection()
    openDialog()
    fireEvent.change(screen.getByLabelText('Confirma con tu contraseña'), { target: { value: 'Secreta123' } })
    fireEvent.click(getButton('Eliminar definitivamente'))

    await waitFor(() =>
      expect(screen.getByRole('alert')).toHaveTextContent('Eres el único administrador: crea otro antes de eliminar tu cuenta.'),
    )
    expect(useAuthStore.getState().isAuthenticated).toBe(true)
  })

  it('V-0037: con algo por cerrar muestra la lista del backend, y se limpia al volver a intentar', async () => {
    mockedDelete.mockRejectedValueOnce(
      apiError(409, {
        detail: 'Antes de eliminar tu cuenta, cierra lo que tienes pendiente.',
        code: 'pending_items',
        pending: [
          'Tienes 2 ventas por entregar: entrégalas antes de eliminar tu cuenta.',
          'Tienes 1 subasta activa: espera a que termine antes de eliminar tu cuenta.',
        ],
      }),
    )
    renderSection()
    openDialog()
    fireEvent.change(screen.getByLabelText('Confirma con tu contraseña'), { target: { value: 'Secreta123' } })
    fireEvent.click(getButton('Eliminar definitivamente'))

    const alerta = await screen.findByRole('alert')
    expect(alerta).toHaveTextContent('Antes de eliminar tu cuenta, cierra lo que tienes pendiente.')
    expect(Array.from(alerta.querySelectorAll('li'), (li) => li.textContent)).toEqual([
      'Tienes 2 ventas por entregar: entrégalas antes de eliminar tu cuenta.',
      'Tienes 1 subasta activa: espera a que termine antes de eliminar tu cuenta.',
    ])
    expect(useAuthStore.getState().isAuthenticated).toBe(true)

    // Otro intento: la lista anterior no se queda mientras se espera la respuesta
    mockedDelete.mockReturnValueOnce(new Promise(() => {}))
    fireEvent.click(getButton('Eliminar definitivamente'))
    expect(screen.queryByRole('alert')).not.toBeInTheDocument()

    // Al cerrar el diálogo y volver a abrirlo no queda nada del intento anterior
    fireEvent.click(getButton('Cancelar'))
    openDialog()
    expect(screen.queryByRole('alert')).not.toBeInTheDocument()
  })

  it('muestra cualquier error del servidor y mantiene la sesión', async () => {
    mockedDelete.mockRejectedValueOnce(apiError(500, { detail: 'Ocurrió un error al eliminar tu cuenta.' }))
    renderSection()
    openDialog()
    fireEvent.change(screen.getByLabelText('Confirma con tu contraseña'), { target: { value: 'Secreta123' } })
    fireEvent.click(getButton('Eliminar definitivamente'))

    await waitFor(() =>
      expect(screen.getByRole('alert')).toHaveTextContent('Ocurrió un error al eliminar tu cuenta.'),
    )
    expect(screen.getByRole('alertdialog')).toBeInTheDocument()
    expect(useAuthStore.getState().isAuthenticated).toBe(true)
  })
})
