import { describe, it, expect, beforeEach, vi } from 'vitest'
import { QueryClient, QueryClientProvider } from '@tanstack/react-query'
import { fireEvent, render, screen, waitFor, within } from '@testing-library/react'
import { AxiosError, type AxiosResponse } from 'axios'
import { MemoryRouter } from 'react-router-dom'

import { createAdminUser, enableUserBids, listAdminUsers, updateAdminUser, type AdminUserListItem } from '@/api/admin.api'
import AdminUsersPage from '@/pages/admin/AdminUsersPage'
import { useAuthStore } from '@/store/authStore'
import { paginaDeUsuarios } from '@/test/fixtures'

const toast = vi.hoisted(() => ({ success: vi.fn(), error: vi.fn() }))
vi.mock('sonner', () => ({ toast }))
vi.mock('@/api/admin.api', () => ({
  createAdminUser: vi.fn(),
  listAdminUsers: vi.fn(),
  updateAdminUser: vi.fn(),
  deleteAdminUser: vi.fn(),
  enableUserBids: vi.fn(),
}))

const mockedList = vi.mocked(listAdminUsers)
const mockedUpdate = vi.mocked(updateAdminUser)
const mockedCreate = vi.mocked(createAdminUser)
const mockedEnableBids = vi.mocked(enableUserBids)

function user(overrides: Partial<AdminUserListItem>): AdminUserListItem {
  return {
    id: 'u2',
    email: 'ana@test.com',
    first_name: 'Ana',
    last_name: 'Mora',
    role: 'buyer',
    is_active: true,
    is_verified: true,
    ...overrides,
  } as AdminUserListItem
}

const ME = user({ id: 'admin1', email: 'yo@test.com', first_name: 'Yo', last_name: 'Admin', role: 'admin' })
const ANA = user({})
const SUSPENDIDA = user({ id: 'u3', email: 'sus@test.com', first_name: 'Sus', last_name: 'Pendida', is_active: false })

function renderPage() {
  const queryClient = new QueryClient({ defaultOptions: { queries: { retry: false } } })
  return render(
    <QueryClientProvider client={queryClient}>
      <MemoryRouter>
        <AdminUsersPage />
      </MemoryRouter>
    </QueryClientProvider>,
  )
}

describe('AdminUsersPage', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    useAuthStore.getState().setAuth(ME as never, 'access', 'refresh')
    mockedList.mockResolvedValue(paginaDeUsuarios([ME, ANA, SUSPENDIDA]))
  })

  it('pagina en el servidor: muestra el total, avanza de página y vuelve a la primera al filtrar', async () => {
    mockedList.mockImplementation(async (filters = {}) =>
      filters.page === 2
        ? paginaDeUsuarios([SUSPENDIDA], { count: 21, previous: 'p1', page: 2 })
        : paginaDeUsuarios([ME, ANA], { count: 21, next: 'p2' }),
    )
    renderPage()
    expect(await screen.findByText('21 usuarios registrados')).toBeInTheDocument()
    expect(screen.getByText('Página 1')).toBeInTheDocument()
    expect(screen.getByRole('button', { name: '← Anterior' })).toBeDisabled()

    fireEvent.click(screen.getByRole('button', { name: 'Siguiente →' }))
    expect(await screen.findByText('sus@test.com')).toBeInTheDocument()
    expect(screen.getByText('Página 2')).toBeInTheDocument()
    expect(mockedList).toHaveBeenLastCalledWith(expect.objectContaining({ page: 2 }))

    fireEvent.change(screen.getByRole('combobox', { name: 'Filtrar por rol' }), { target: { value: 'artist' } })
    await waitFor(() => expect(mockedList).toHaveBeenLastCalledWith(expect.objectContaining({ page: 1, role: 'artist' })))
  })

  it('si la página pedida quedó vacía, muestra el número de la que llegó', async () => {
    // Pedir la página 2 devuelve la 1 (listAdminUsers retrocede cuando la página ya no existe)
    mockedList.mockImplementation(async (filters = {}) =>
      paginaDeUsuarios([ME], { count: 1, next: filters.page === 2 ? null : 'p2' }),
    )
    renderPage()
    fireEvent.click(await screen.findByRole('button', { name: 'Siguiente →' }))
    await waitFor(() => expect(mockedList).toHaveBeenLastCalledWith(expect.objectContaining({ page: 2 })))
    expect(await screen.findByText('1 usuario registrado')).toBeInTheDocument()
    expect(screen.queryByText('Página 2')).not.toBeInTheDocument()
  })

  it('muestra la insignia "Suspendida" en las cuentas inactivas', async () => {
    renderPage()
    expect(await screen.findByText('Suspendida')).toBeInTheDocument()
    expect(screen.getByRole('button', { name: /Restaurar/ })).toBeInTheDocument()
  })

  it('cambia el rol tras confirmar', async () => {
    mockedUpdate.mockResolvedValueOnce(ANA)
    renderPage()
    fireEvent.change(await screen.findByLabelText('Rol de ana@test.com'), { target: { value: 'artist' } })

    const dialog = screen.getByRole('alertdialog')
    expect(dialog).toHaveTextContent('Artista')
    fireEvent.click(within(dialog).getByRole('button', { name: 'Cambiar rol' }))

    await waitFor(() => expect(mockedUpdate).toHaveBeenCalledWith('u2', { role: 'artist' }))
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Rol actualizado.'))
  })

  it('no cambia nada si se cancela la confirmación', async () => {
    renderPage()
    fireEvent.change(await screen.findByLabelText('Rol de ana@test.com'), { target: { value: 'artist' } })
    fireEvent.click(within(screen.getByRole('alertdialog')).getByRole('button', { name: 'Cancelar' }))

    expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument()
    expect(mockedUpdate).not.toHaveBeenCalled()
  })

  it('el administrador no puede quitarse su propio rol ni suspenderse', async () => {
    renderPage()
    const own = await screen.findByLabelText('Rol de yo@test.com')
    expect(own).toBeDisabled()
    fireEvent.change(own, { target: { value: 'buyer' } })
    expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument()
    expect(mockedUpdate).not.toHaveBeenCalled()
    // Solo las filas ajenas ofrecen Suspender / Restaurar
    expect(screen.getAllByRole('button', { name: /Suspender|Restaurar/ })).toHaveLength(2)
  })

  it('suspende una cuenta tras confirmar', async () => {
    mockedUpdate.mockResolvedValueOnce(ANA)
    renderPage()
    await screen.findByText('Ana Mora')
    fireEvent.click(screen.getByRole('button', { name: /Suspender/ }))
    const dialogo = within(screen.getByRole('alertdialog'))
    // V-0037 (G): sin la razón no se suspende; la persona la recibe por correo
    expect(dialogo.getByText(/Le enviamos por correo esta razón/)).toBeInTheDocument()
    expect(dialogo.getByRole('button', { name: 'Suspender' })).toBeDisabled()
    fireEvent.change(dialogo.getByLabelText('Razón de la suspensión'), { target: { value: '   ' } })
    expect(dialogo.getByRole('button', { name: 'Suspender' })).toBeDisabled()
    fireEvent.change(dialogo.getByLabelText('Razón de la suspensión'), { target: { value: ' Suplantó a otra persona. ' } })
    fireEvent.click(dialogo.getByRole('button', { name: 'Suspender' }))

    await waitFor(() =>
      expect(mockedUpdate).toHaveBeenCalledWith('u2', { is_active: false, suspension_reason: 'Suplantó a otra persona.' }),
    )
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Cuenta suspendida. Le enviamos la razón por correo.'))
  })

  it('cancelar la suspensión borra la razón escrita', async () => {
    renderPage()
    await screen.findByText('Ana Mora')
    fireEvent.click(screen.getByRole('button', { name: /Suspender/ }))
    fireEvent.change(screen.getByLabelText('Razón de la suspensión'), { target: { value: 'Algo' } })
    fireEvent.click(within(screen.getByRole('alertdialog')).getByRole('button', { name: /Cancelar/ }))
    await waitFor(() => expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument())
    fireEvent.click(screen.getByRole('button', { name: /Suspender/ }))
    expect(screen.getByLabelText('Razón de la suspensión')).toHaveValue('')
    expect(mockedUpdate).not.toHaveBeenCalled()
  })

  it('restaura una cuenta suspendida tras confirmar', async () => {
    mockedUpdate.mockResolvedValueOnce(SUSPENDIDA)
    renderPage()
    fireEvent.click(await screen.findByRole('button', { name: /Restaurar/ }))
    fireEvent.click(within(screen.getByRole('alertdialog')).getByRole('button', { name: 'Restaurar' }))

    await waitFor(() => expect(mockedUpdate).toHaveBeenCalledWith('u3', { is_active: true }))
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Cuenta restaurada.'))
  })

  it('muestra el error del backend si falla el cambio', async () => {
    mockedUpdate.mockRejectedValueOnce(
      new AxiosError('x', 'ERR', undefined, undefined, {
        status: 400,
        data: { role: ['Opción inválida.'] },
      } as AxiosResponse),
    )
    renderPage()
    fireEvent.change(await screen.findByLabelText('Rol de ana@test.com'), { target: { value: 'artist' } })
    fireEvent.click(within(screen.getByRole('alertdialog')).getByRole('button', { name: 'Cambiar rol' }))

    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('Opción inválida.'))
  })

  it('pide el listado filtrado por rol y por estado', async () => {
    renderPage()
    await screen.findByText('Ana Mora')
    fireEvent.change(screen.getByLabelText('Filtrar por rol'), { target: { value: 'artist' } })
    await waitFor(() => expect(mockedList).toHaveBeenLastCalledWith({ role: 'artist', is_active: undefined, page: 1 }))

    fireEvent.change(screen.getByLabelText('Filtrar por estado'), { target: { value: 'suspended' } })
    await waitFor(() => expect(mockedList).toHaveBeenLastCalledWith({ role: 'artist', is_active: false, page: 1 }))

    fireEvent.change(screen.getByLabelText('Filtrar por estado'), { target: { value: 'active' } })
    await waitFor(() => expect(mockedList).toHaveBeenLastCalledWith({ role: 'artist', is_active: true, page: 1 }))

    fireEvent.change(screen.getByLabelText('Filtrar por estado'), { target: { value: 'bids_blocked' } })
    await waitFor(() =>
      expect(mockedList).toHaveBeenLastCalledWith({ role: 'artist', is_active: undefined, bids_blocked: true, page: 1 }),
    )
  })

  describe('#508: pujas bloqueadas por subastas sin pagar', () => {
    const BLOQUEADA = user({ bids_blocked: true, unpaid_auction_wins: 2 })

    beforeEach(() => {
      mockedList.mockResolvedValue(paginaDeUsuarios([ME, BLOQUEADA]))
    })

    it('marca la cuenta y solo a ella le ofrece «Habilitar pujas»', async () => {
      renderPage()
      const fila = (await screen.findByText('ana@test.com')).closest('tr')!
      expect(within(fila).getByText('Pujas bloqueadas')).toBeInTheDocument()
      expect(within(fila).getByRole('button', { name: 'Habilitar pujas' })).toBeInTheDocument()
      expect(screen.getAllByRole('button', { name: 'Habilitar pujas' })).toHaveLength(1)
    })

    it('habilita las pujas tras confirmar y avisa', async () => {
      mockedEnableBids.mockResolvedValueOnce(undefined as never)
      renderPage()
      fireEvent.click(await screen.findByRole('button', { name: 'Habilitar pujas' }))

      const dialog = screen.getByRole('alertdialog')
      expect(dialog).toHaveTextContent(
        '¿Habilitar las pujas de Ana Mora? Tiene 2 subastas ganadas sin pagar; el conteo vuelve a cero.',
      )
      fireEvent.click(within(dialog).getByRole('button', { name: 'Habilitar pujas' }))

      await waitFor(() => expect(mockedEnableBids).toHaveBeenCalledWith('u2'))
      await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Pujas habilitadas.'))
      expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument()
    })

    it('muestra el error del backend si no se pueden habilitar', async () => {
      mockedEnableBids.mockRejectedValueOnce(
        new AxiosError('x', 'ERR', undefined, undefined, {
          status: 404,
          data: { detail: 'Usuario no encontrado.' },
        } as AxiosResponse),
      )
      renderPage()
      fireEvent.click(await screen.findByRole('button', { name: 'Habilitar pujas' }))
      fireEvent.click(within(screen.getByRole('alertdialog')).getByRole('button', { name: 'Habilitar pujas' }))

      await waitFor(() => expect(toast.error).toHaveBeenCalledWith('Usuario no encontrado.'))
      expect(toast.success).not.toHaveBeenCalled()
    })
  })

  describe('RF34: crear cuentas', () => {
    function llenar() {
      fireEvent.change(screen.getByLabelText('Nombre'), { target: { value: '  Gina ' } })
      fireEvent.change(screen.getByLabelText('Apellido'), { target: { value: 'Paz' } })
      fireEvent.change(screen.getByLabelText('Correo electrónico'), { target: { value: 'gina@test.com' } })
    }

    it('crea un gestor cultural, avisa con el correo y cierra el formulario', async () => {
      mockedCreate.mockResolvedValueOnce(user({ id: 'n1', email: 'gina@test.com', role: 'cultural_manager' }))
      renderPage()
      fireEvent.click(await screen.findByText('Crear cuenta'))
      llenar()
      fireEvent.click(within(screen.getByRole('form', { name: 'Crear cuenta' })).getByText('Crear cuenta'))
      // TanStack Query pasa un segundo argumento (el contexto de la mutación): se comprueba solo el primero
      await waitFor(() =>
        expect(mockedCreate.mock.calls[0][0]).toEqual({ first_name: 'Gina', last_name: 'Paz', email: 'gina@test.com', role: 'cultural_manager', phone: '' }),
      )
      await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Cuenta creada. Enviamos la contraseña temporal a gina@test.com.'))
      expect(screen.queryByRole('form', { name: 'Crear cuenta' })).not.toBeInTheDocument()
    })

    it('valida antes de enviar y muestra los errores por campo del servidor', async () => {
      mockedCreate.mockRejectedValueOnce(
        new AxiosError('400', '400', undefined, undefined, { status: 400, data: { email: ['Ya existe un usuario con este correo.'] } } as AxiosResponse),
      )
      renderPage()
      fireEvent.click(await screen.findByText('Crear cuenta'))
      const form = screen.getByRole('form', { name: 'Crear cuenta' })
      fireEvent.click(within(form).getByText('Crear cuenta'))
      expect(screen.getByText('Escribe el nombre.')).toBeInTheDocument()
      expect(screen.getByText('Escribe el apellido.')).toBeInTheDocument()
      expect(screen.getByText('Escribe un correo electrónico válido.')).toBeInTheDocument()
      expect(mockedCreate).not.toHaveBeenCalled()
      llenar()
      fireEvent.change(screen.getByLabelText('Rol'), { target: { value: 'admin' } })
      fireEvent.change(screen.getByLabelText('Teléfono (opcional)'), { target: { value: '3001234567' } })
      fireEvent.click(within(form).getByText('Crear cuenta'))
      expect(await screen.findByText('Ya existe un usuario con este correo.')).toBeInTheDocument()
      expect(mockedCreate.mock.calls[0][0]).toEqual(expect.objectContaining({ role: 'admin', phone: '3001234567' }))
      expect(toast.error).not.toHaveBeenCalled()
      fireEvent.click(within(form).getByText('Cancelar'))
      expect(screen.queryByRole('form', { name: 'Crear cuenta' })).not.toBeInTheDocument()
    })

    it('un error sin campos se avisa con un mensaje y el botón se bloquea mientras crea', async () => {
      let rechazar: (e: unknown) => void = () => {}
      mockedCreate.mockReturnValueOnce(new Promise((_, reject) => { rechazar = reject }))
      renderPage()
      fireEvent.click(await screen.findByText('Crear cuenta'))
      llenar()
      fireEvent.click(within(screen.getByRole('form', { name: 'Crear cuenta' })).getByText('Crear cuenta'))
      expect(await screen.findByText('Creando…')).toBeInTheDocument()
      rechazar(new Error('Sin conexión'))
      await waitFor(() => expect(toast.error).toHaveBeenCalledWith('Sin conexión'))
    })
  })
})
