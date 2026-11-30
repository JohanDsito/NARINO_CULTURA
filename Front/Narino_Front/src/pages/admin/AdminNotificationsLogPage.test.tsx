import { describe, it, expect, beforeEach, vi } from 'vitest'
import { fireEvent, screen, within } from '@testing-library/react'

import { getAdminNotificationsLog, type AdminNotificationLogEntry } from '@/api/admin.api'
import AdminNotificationsLogPage, { LOG_PAGE_SIZE } from '@/pages/admin/AdminNotificationsLogPage'
import { renderWithProviders } from '@/test/render'
import { getButton } from '@/test/queries'

vi.mock('@/api/admin.api', () => ({ getAdminNotificationsLog: vi.fn() }))
const mockedLog = vi.mocked(getAdminNotificationsLog)

function entry(overrides: Partial<AdminNotificationLogEntry> = {}): AdminNotificationLogEntry {
  return {
    id: 'n1',
    notification_type: 'PAYMENT_WEBHOOK',
    status: 'ENVIADO',
    user_email: 'ana@test.com',
    // Hora local (no un ISO con zona): la página la muestra igual en cualquier huso, como en la CI (UTC)
    sent_at: new Date(2026, 10, 29, 15, 30).toISOString(),
    ...overrides,
  }
}

// Consultas dirigidas: con cientos de filas, getByRole/getAllByRole sobre la página entera revisa la accesibilidad de
// cada elemento y, con la máquina cargada, la prueba se pasaba de los 20 s. Lo que se comprueba no cambia.
const rows = () => document.querySelectorAll<HTMLElement>('tbody tr')
const status = () => {
  const el = screen.getByText(/^Mostrando \d+ de \d+$/)
  expect(el).toHaveAttribute('role', 'status')
  return el
}

describe('AdminNotificationsLogPage', () => {
  beforeEach(() => vi.clearAllMocks())

  it('mientras carga muestra el esqueleto', () => {
    mockedLog.mockReturnValue(new Promise(() => {}))
    const { container } = renderWithProviders(<AdminNotificationsLogPage />)
    expect(container.querySelectorAll('.animate-pulse')).toHaveLength(5)
  })

  it('muestra fecha, tipo con su código, destinatario y estado', async () => {
    mockedLog.mockResolvedValue([
      entry(),
      entry({ id: 'n2', notification_type: 'ARTWORK_SOLD', status: 'FALLIDO', user_email: null }),
      entry({ id: 'n3', notification_type: 'AUCTION_BID', status: 'ESTADO_NUEVO' }),
    ])
    renderWithProviders(<AdminNotificationsLogPage />)
    expect(screen.getByRole('heading', { level: 1, name: 'Registro de avisos' })).toBeInTheDocument()
    // El encabezado se pinta antes de que lleguen los datos: se espera una fila
    await screen.findByText('Sin destinatario')

    const [pago, venta, puja] = rows()
    expect(within(pago).getByText('29 nov 2026, 15:30')).toBeInTheDocument()
    expect(within(pago).getByText('Pago')).toBeInTheDocument()
    expect(within(pago).getByText('PAYMENT_WEBHOOK')).toBeInTheDocument()
    expect(within(pago).getByText('ana@test.com')).toBeInTheDocument()
    expect(within(pago).getByText('Enviado')).toBeInTheDocument()
    // ARTWORK_SOLD solo va por correo: no tiene etiqueta de bandeja y se ve su código
    expect(within(venta).getAllByText('ARTWORK_SOLD')).toHaveLength(2)
    expect(within(venta).getByText('Sin destinatario')).toBeInTheDocument()
    expect(within(venta).getByText('Fallido')).toBeInTheDocument()
    // Un estado que esta versión no conoce se muestra tal cual
    expect(within(puja).getByText('ESTADO_NUEVO')).toBeInTheDocument()
    expect(status()).toHaveTextContent('Mostrando 3 de 3')
  })

  it('filtra por estado y por tipo, y avisa si nada coincide', async () => {
    mockedLog.mockResolvedValue([
      entry({ id: 'a', notification_type: 'PAYMENT_WEBHOOK', status: 'ENVIADO' }),
      entry({ id: 'b', notification_type: 'AUCTION_BID', status: 'FALLIDO' }),
      entry({ id: 'c', notification_type: 'AUCTION_BID', status: 'ENVIADO' }),
    ])
    renderWithProviders(<AdminNotificationsLogPage />)
    const estado = await screen.findByLabelText('Estado')
    const tipo = screen.getByLabelText('Tipo')
    // Los tipos del filtro son los que aparecen en el registro, por su etiqueta
    expect(within(tipo).getAllByRole('option').map((o) => o.textContent)).toEqual(['Todos', 'Pago', 'Puja'])
    expect(within(estado).getAllByRole('option').map((o) => o.textContent)).toEqual([
      'Todos', 'Pendiente', 'Enviado', 'Fallido', 'Sin correo',
    ])

    fireEvent.change(estado, { target: { value: 'ENVIADO' } })
    expect(rows()).toHaveLength(2)
    fireEvent.change(tipo, { target: { value: 'AUCTION_BID' } })
    expect(rows()).toHaveLength(1)
    expect(status()).toHaveTextContent('Mostrando 1 de 1')

    fireEvent.change(estado, { target: { value: 'SIN_CORREO' } })
    expect(screen.getByText('Ningún aviso coincide con los filtros.')).toBeInTheDocument()
    expect(screen.queryByRole('table')).not.toBeInTheDocument()
  })

  it('pinta de a 100 filas y "Mostrar más" trae las siguientes; un filtro vuelve a la primera tanda', async () => {
    const total = LOG_PAGE_SIZE * 2 + 30
    mockedLog.mockResolvedValue(
      Array.from({ length: total }, (_, i) =>
        entry({ id: `n${i}`, status: i % 2 === 0 ? 'ENVIADO' : 'FALLIDO' }),
      ),
    )
    renderWithProviders(<AdminNotificationsLogPage />)
    expect(await screen.findByText(/^Mostrando \d+ de \d+$/)).toHaveTextContent(`Mostrando 100 de ${total}`)
    expect(rows()).toHaveLength(100)

    fireEvent.click(getButton('Mostrar 100 más'))
    expect(rows()).toHaveLength(200)
    fireEvent.click(getButton('Mostrar 30 más'))
    expect(rows()).toHaveLength(total)
    expect(screen.queryByText(/^Mostrar \d+ más$/)).not.toBeInTheDocument()

    fireEvent.change(screen.getByLabelText('Estado'), { target: { value: 'ENVIADO' } })
    expect(status()).toHaveTextContent('Mostrando 100 de 115')
    fireEvent.change(screen.getByLabelText('Tipo'), { target: { value: 'PAYMENT_WEBHOOK' } })
    expect(status()).toHaveTextContent('Mostrando 100 de 115')
  })

  it('sin avisos lo dice', async () => {
    mockedLog.mockResolvedValue([])
    renderWithProviders(<AdminNotificationsLogPage />)
    expect(await screen.findByText('Todavía no hay avisos registrados.')).toBeInTheDocument()
    expect(screen.queryByLabelText('Estado')).not.toBeInTheDocument()
  })

  it('si no carga, avisa y "Reintentar" vuelve a pedirlo', async () => {
    mockedLog.mockRejectedValueOnce(new Error('red')).mockResolvedValueOnce([entry()])
    renderWithProviders(<AdminNotificationsLogPage />)
    expect(await screen.findByText('No se pudo cargar el registro de avisos.')).toBeInTheDocument()
    fireEvent.click(getButton('Reintentar'))
    expect(await screen.findByText('ana@test.com')).toBeInTheDocument()
    expect(mockedLog).toHaveBeenCalledTimes(2)
  })
})
