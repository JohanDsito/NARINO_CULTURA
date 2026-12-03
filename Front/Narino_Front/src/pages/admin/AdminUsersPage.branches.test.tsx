import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest'
import { act, fireEvent, screen, waitFor, within } from '@testing-library/react'
import { AxiosError, type AxiosResponse } from 'axios'

import { deleteAdminUser, listAdminUsers, updateAdminUser, type AdminUserListItem } from '@/api/admin.api'
import AdminUsersPage from '@/pages/admin/AdminUsersPage'
import { useAuthStore } from '@/store/authStore'
import { paginaDeUsuarios } from '@/test/fixtures'
import { renderWithProviders } from '@/test/render'
import { findButton, getButton } from '@/test/queries'

const toast = vi.hoisted(() => ({ success: vi.fn(), error: vi.fn() }))
vi.mock('sonner', () => ({ toast }))
vi.mock('@/api/admin.api', () => ({ createAdminUser: vi.fn(), listAdminUsers: vi.fn(), updateAdminUser: vi.fn(), deleteAdminUser: vi.fn(), enableUserBids: vi.fn() }))

const mockedList = vi.mocked(listAdminUsers)
const mockedUpdate = vi.mocked(updateAdminUser)
const mockedDelete = vi.mocked(deleteAdminUser)

function user(overrides: Partial<AdminUserListItem>): AdminUserListItem {
  return {
    id: 'u2', email: 'ana@test.com', first_name: 'Ana', last_name: 'Mora', role: 'buyer', is_active: true, is_verified: true,
    ...overrides,
  } as AdminUserListItem
}

/** Pulsa un botón del diálogo de confirmación (la fila tiene otro «Eliminar»). */
async function enDialogo(nombre: string) {
  fireEvent.click(within(await screen.findByRole('alertdialog')).getByRole('button', { name: nombre }))
}

const ME = user({ id: 'admin1', email: 'yo@test.com', first_name: 'Yo', last_name: 'Admin', role: 'admin' })
const ANA = user({})

describe('AdminUsersPage: eliminación, búsqueda y estados', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    useAuthStore.setState({ user: ME as never, isAuthenticated: true })
    mockedList.mockResolvedValue(paginaDeUsuarios([ME, ANA]))
  })
  afterEach(() => vi.restoreAllMocks())

  it('si una obra de la cuenta se está pagando, muestra el mensaje del servidor y no la elimina', async () => {
    mockedDelete.mockRejectedValueOnce(
      new AxiosError('x', 'ERR', undefined, undefined, {
        status: 409,
        data: { detail: 'Hay un pago en curso por una de las obras: no se puede eliminar todavía. Intenta de nuevo en unas horas.', code: 'payment_in_progress' },
      } as AxiosResponse),
    )
    renderWithProviders(<AdminUsersPage />)
    await screen.findByText('Ana Mora')
    fireEvent.click(getButton(/Eliminar/))
    await enDialogo('Eliminar')
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('Hay un pago en curso por una de las obras: no se puede eliminar todavía. Intenta de nuevo en unas horas.'))
    expect(toast.success).not.toHaveBeenCalled()
  })

  it('eliminar pide confirmación en el diálogo; cancelado no borra, aceptado borra y avisa', async () => {
    mockedDelete.mockResolvedValueOnce(undefined)
    renderWithProviders(<AdminUsersPage />)
    await screen.findByText('Ana Mora')
    const deleteButton = getButton(/Eliminar/)
    fireEvent.click(deleteButton)
    const dialogo = await screen.findByRole('alertdialog', { name: 'Eliminar usuario' })
    expect(dialogo).toHaveTextContent('¿Eliminar permanentemente a Ana Mora (ana@test.com)?')
    await enDialogo('Cancelar')
    await waitFor(() => expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument())
    expect(mockedDelete).not.toHaveBeenCalled()

    fireEvent.click(deleteButton)
    await enDialogo('Eliminar')
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Usuario eliminado.'))
    expect(mockedDelete.mock.calls[0][0]).toBe('u2')
  })

  it('si el servidor no deja eliminar muestra su mensaje', async () => {
    mockedDelete.mockRejectedValue(new Error('El usuario tiene ventas'))
    renderWithProviders(<AdminUsersPage />)
    fireEvent.click(await findButton(/Eliminar/))
    await enDialogo('Eliminar')
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('El usuario tiene ventas'))
  })

  it('la búsqueda va al servidor (recortada y sin una petición por tecla) y avisa cuando no hay resultados', async () => {
    const all = (await mockedList()).results
    // El servidor responde solo con quienes coinciden; aquí se imita su búsqueda por palabras
    mockedList.mockImplementation(async (filters = {}) => {
      const words = (filters.search ?? '').toLowerCase().split(/\s+/).filter(Boolean)
      return paginaDeUsuarios(
        all.filter((u) =>
          words.every((w) => [u.email, u.first_name, u.last_name].some((f) => f.toLowerCase().includes(w))),
        ),
      )
    })
    renderWithProviders(<AdminUsersPage />)
    await screen.findByText('Ana Mora')
    const search = screen.getByLabelText('Buscar usuarios')
    fireEvent.change(search, { target: { value: 'A' } })
    fireEvent.change(search, { target: { value: '  ANA@ ' } })
    await waitFor(() => expect(screen.getByText('1 usuario encontrado')).toBeInTheDocument())
    expect(mockedList).toHaveBeenLastCalledWith({ role: undefined, is_active: undefined, search: 'ANA@', page: 1 })
    // La letra suelta "A" nunca llegó al servidor: se esperó a que dejara de escribir
    expect(mockedList.mock.calls.some(([f]) => f?.search === 'A')).toBe(false)
    expect(screen.queryByText('Yo Admin')).not.toBeInTheDocument()
    fireEvent.change(search, { target: { value: 'yo adm' } })
    expect(await screen.findByText('(tú)')).toBeInTheDocument()
    expect(screen.getByText('yo@test.com', { selector: 'td' })).toBeInTheDocument()
    fireEvent.change(search, { target: { value: 'nadie' } })
    expect(await screen.findByText('Sin resultados para tu búsqueda.')).toBeInTheDocument()
    // Sin búsqueda vuelve la lista completa (la consulta inicial, que ya estaba en caché)
    fireEvent.change(search, { target: { value: '' } })
    expect(await screen.findByText('Ana Mora')).toBeInTheDocument()
    expect(screen.getByText('(tú)')).toBeInTheDocument()
  })

  it('sin usuarios registrados muestra el mensaje de vacío y el plural', async () => {
    mockedList.mockResolvedValue(paginaDeUsuarios([]))
    renderWithProviders(<AdminUsersPage />)
    expect(await screen.findByText('No hay usuarios registrados.')).toBeInTheDocument()
    expect(screen.getByText('0 usuarios registrados')).toBeInTheDocument()
  })

  it('si no carga el listado lo reintenta una vez y después lo avisa', async () => {
    // La página reintenta una vez (retry: 1) y TanStack Query espera 1 s antes del reintento: el reloj es falso
    vi.useFakeTimers()
    try {
      mockedList.mockRejectedValue(new Error('x'))
      renderWithProviders(<AdminUsersPage />)
      await act(() => vi.advanceTimersByTimeAsync(0))
      expect(mockedList).toHaveBeenCalledTimes(1)
      expect(screen.queryByText(/No se pudo cargar el listado de usuarios/)).not.toBeInTheDocument()

      await act(() => vi.advanceTimersByTimeAsync(1000))
      expect(mockedList).toHaveBeenCalledTimes(2)
      // TanStack Query avisa a la pantalla con un setTimeout(0) (notifyManager); el reloj falso lo corre 1 ms después
      await act(() => vi.advanceTimersByTimeAsync(1))
      expect(screen.getByText(/No se pudo cargar el listado de usuarios/)).toBeInTheDocument()
    } finally {
      vi.useRealTimers()
    }
  })

  it('cambiar al mismo rol no abre confirmación', async () => {
    renderWithProviders(<AdminUsersPage />)
    fireEvent.change(await screen.findByLabelText('Rol de ana@test.com'), { target: { value: 'buyer' } })
    expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument()
  })

  it('usuario sin nombre se muestra por su correo en el aviso, y su inicial sale del correo', async () => {
    mockedList.mockResolvedValue(paginaDeUsuarios([ME, user({ id: 'u9', email: 'zeta@test.com', first_name: '', last_name: '', is_verified: false })]))
    renderWithProviders(<AdminUsersPage />)
    await screen.findByText('zeta@test.com', { selector: 'td' })
    expect(screen.getByText('Z')).toBeInTheDocument()
    expect(screen.getByText('Sin verificar')).toBeInTheDocument()
    fireEvent.change(screen.getByLabelText('Rol de zeta@test.com'), { target: { value: 'artist' } })
    expect(screen.getByRole('alertdialog')).toHaveTextContent('zeta@test.com')
  })

  it('mientras guarda el cambio el diálogo dice "Guardando…"', async () => {
    mockedUpdate.mockReturnValue(new Promise(() => {}))
    renderWithProviders(<AdminUsersPage />)
    fireEvent.change(await screen.findByLabelText('Rol de ana@test.com'), { target: { value: 'artist' } })
    fireEvent.click(getButton('Cambiar rol'))
    expect(await findButton('Guardando…')).toBeDisabled()
  })

  it('el diálogo cierra con "Cancelar"', async () => {
    renderWithProviders(<AdminUsersPage />)
    fireEvent.change(await screen.findByLabelText('Rol de ana@test.com'), { target: { value: 'artist' } })
    fireEvent.click(getButton('Cancelar'))
    expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument()
  })

  it('la lista pide al servidor el listado filtrado al cambiar el rol y el estado', async () => {
    renderWithProviders(<AdminUsersPage />)
    await screen.findByText('Ana Mora')
    fireEvent.change(screen.getByLabelText('Filtrar por rol'), { target: { value: 'artist' } })
    await waitFor(() => expect(mockedList).toHaveBeenLastCalledWith({ role: 'artist', is_active: undefined, search: undefined, page: 1 }))
    fireEvent.change(screen.getByLabelText('Filtrar por estado'), { target: { value: 'active' } })
    await waitFor(() => expect(mockedList).toHaveBeenLastCalledWith({ role: 'artist', is_active: true, search: undefined, page: 1 }))
    fireEvent.change(screen.getByLabelText('Filtrar por estado'), { target: { value: 'suspended' } })
    await waitFor(() => expect(mockedList).toHaveBeenLastCalledWith({ role: 'artist', is_active: false, search: undefined, page: 1 }))
  })
})
