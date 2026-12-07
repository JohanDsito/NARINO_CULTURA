import { describe, it, expect, beforeEach, vi } from 'vitest'
import { fireEvent, screen, within } from '@testing-library/react'

import { getAuditLog, type AuditLogEntry } from '@/api/admin.api'
import type { PaginatedResponse } from '@/types'
import AdminAuditLogPage from '@/pages/admin/AdminAuditLogPage'
import { renderWithProviders } from '@/test/render'
import { getButton } from '@/test/queries'

vi.mock('@/api/admin.api', () => ({ getAuditLog: vi.fn() }))
const mockedLog = vi.mocked(getAuditLog)

function entrada(overrides: Partial<AuditLogEntry> = {}): AuditLogEntry {
  return {
    id: 'a1',
    // Hora local: la página la muestra igual en cualquier huso, como en la CI (UTC)
    created_at: new Date(2026, 11, 7, 9, 15).toISOString(),
    actor_email: 'admin@narino.co',
    action: 'USUARIO_EDITADO',
    action_label: 'Editó una cuenta',
    target_type: 'cuenta',
    target_id: 'u1',
    target_label: 'rosa@narino.co',
    changes: { role: ['COMPRADOR', 'ARTISTA'], is_active: [true, false] },
    detail: 'Suplantación.',
    ...overrides,
  }
}

function pagina(results: AuditLogEntry[], next: string | null = null, count = results.length): PaginatedResponse<AuditLogEntry> {
  return { count, next, previous: null, results }
}

const filas = () => document.querySelectorAll<HTMLElement>('tbody tr')

describe('AdminAuditLogPage (HU-07, HU-31, HU-42)', () => {
  beforeEach(() => vi.clearAllMocks())

  it('mientras carga muestra el esqueleto', () => {
    mockedLog.mockReturnValue(new Promise(() => {}))
    const { container } = renderWithProviders(<AdminAuditLogPage />)
    expect(container.querySelectorAll('.animate-pulse')).toHaveLength(5)
  })

  it('muestra fecha, quién, qué hizo, sobre qué y los cambios legibles', async () => {
    mockedLog.mockResolvedValue(
      pagina([entrada(), entrada({ id: 'a2', action_label: 'Habilitó las pujas', target_label: 'luis@narino.co', changes: {}, detail: '' })]),
    )
    renderWithProviders(<AdminAuditLogPage />)
    expect(await screen.findByText('rosa@narino.co')).toBeInTheDocument()
    const [primera, segunda] = filas()
    expect(within(primera).getByText('7 dic 2026, 09:15')).toBeInTheDocument()
    expect(within(primera).getByText('admin@narino.co')).toBeInTheDocument()
    expect(within(primera).getByText('Editó una cuenta')).toBeInTheDocument()
    expect(within(primera).getByText('cuenta')).toBeInTheDocument()
    expect(within(primera).getByText('Rol: Comprador → Artista')).toBeInTheDocument()
    expect(within(primera).getByText('Cuenta activa: Sí → No')).toBeInTheDocument()
    expect(within(primera).getByText('Suplantación.')).toBeInTheDocument()
    // Sin cambios ni detalle: una raya
    expect(within(segunda).getByText('—')).toBeInTheDocument()
    expect(screen.getByText('Mostrando 2 de 2')).toHaveAttribute('role', 'status')
    expect(mockedLog).toHaveBeenCalledWith({ action: '', page: 1 })
  })

  it('el filtro de acción vuelve a pedir el registro con esa acción', async () => {
    mockedLog.mockResolvedValueOnce(pagina([entrada()])).mockResolvedValueOnce(pagina([]))
    renderWithProviders(<AdminAuditLogPage />)
    await screen.findByText('rosa@narino.co')
    fireEvent.change(screen.getByLabelText('Acción'), { target: { value: 'OBRA_ELIMINADA' } })
    expect(await screen.findByText('Ninguna entrada con esa acción.')).toBeInTheDocument()
    expect(mockedLog).toHaveBeenLastCalledWith({ action: 'OBRA_ELIMINADA', page: 1 })
  })

  it('«Cargar más» trae la página siguiente y desaparece al final', async () => {
    let soltar!: (p: PaginatedResponse<AuditLogEntry>) => void
    mockedLog
      .mockResolvedValueOnce(pagina([entrada()], 'http://api/?page=2', 2))
      .mockReturnValueOnce(new Promise((r) => (soltar = r)))
    renderWithProviders(<AdminAuditLogPage />)
    await screen.findByText('Mostrando 1 de 2')
    fireEvent.click(getButton('Cargar más'))
    expect(await screen.findByRole('button', { name: 'Cargando…' })).toBeDisabled()
    expect(mockedLog).toHaveBeenLastCalledWith({ action: '', page: 2 })
    soltar(pagina([entrada({ id: 'a2', target_label: 'luis@narino.co' })], null, 2))
    expect(await screen.findByText('luis@narino.co')).toBeInTheDocument()
    expect(screen.getByText('Mostrando 2 de 2')).toBeInTheDocument()
    expect(screen.queryByText('Cargar más')).not.toBeInTheDocument()
  })

  it('sin entradas lo dice', async () => {
    mockedLog.mockResolvedValue(pagina([]))
    renderWithProviders(<AdminAuditLogPage />)
    expect(await screen.findByText('Todavía no hay cambios registrados.')).toBeInTheDocument()
  })

  it('si no carga, avisa y «Reintentar» vuelve a pedirlo', async () => {
    mockedLog.mockRejectedValueOnce(new Error('red')).mockResolvedValueOnce(pagina([entrada()]))
    renderWithProviders(<AdminAuditLogPage />)
    expect(await screen.findByText('No se pudo cargar el registro de auditoría.')).toBeInTheDocument()
    fireEvent.click(getButton('Reintentar'))
    expect(await screen.findByText('rosa@narino.co')).toBeInTheDocument()
  })
})
