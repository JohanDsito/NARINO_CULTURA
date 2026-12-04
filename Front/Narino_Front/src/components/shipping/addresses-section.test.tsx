import { beforeEach, describe, expect, it, vi } from 'vitest'
import { fireEvent, screen, waitFor, within } from '@testing-library/react'
import { toast } from 'sonner'

import { createAddress, deleteAddress, getAddresses, getDivipola, updateAddress } from '@/api/shipping.api'
import { AddressesSection } from '@/components/shipping/addresses-section'
import { renderWithProviders } from '@/test/render'
import type { Address } from '@/types'

vi.mock('@/api/shipping.api', () => ({
  getAddresses: vi.fn(),
  createAddress: vi.fn(),
  updateAddress: vi.fn(),
  deleteAddress: vi.fn(),
  getDivipola: vi.fn(),
}))
vi.mock('sonner', () => ({ toast: { success: vi.fn(), error: vi.fn() } }))

const mockedGet = vi.mocked(getAddresses)

const direccion = (overrides: Partial<Address> = {}): Address => ({
  id: 'd1',
  recipient_name: 'Carmen',
  recipient_phone: '3001234567',
  municipality: '52001',
  place: { code: '52001', name: 'Pasto', department_code: '52', department_name: 'Nariño' },
  address_line: 'Calle 18 # 25-30',
  neighborhood: 'Centro',
  instructions: 'Torre 2, apto 301',
  is_default: true,
  created_at: '',
  ...overrides,
})

describe('AddressesSection («Mis direcciones»)', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    vi.mocked(getDivipola).mockResolvedValue({
      source: 'DANE',
      updated: '2025-01-24',
      departments: [
        { code: '05', name: 'Antioquia', municipalities: [{ code: '05001', name: 'Medellín' }] },
        { code: '52', name: 'Nariño', municipalities: [{ code: '52001', name: 'Pasto' }, { code: '52356', name: 'Ipiales' }] },
      ],
    })
  })

  it('lista las direcciones con la principal marcada; sin ninguna, lo dice', async () => {
    mockedGet.mockResolvedValue([
      direccion(),
      direccion({ id: 'd2', recipient_name: 'Luis', is_default: false, neighborhood: '', instructions: '', place: null, municipality: '99999' }),
    ])
    renderWithProviders(<AddressesSection />)
    expect(await screen.findByText('Calle 18 # 25-30, Centro · Pasto, Nariño')).toBeInTheDocument()
    expect(screen.getByText('Torre 2, apto 301')).toBeInTheDocument()
    expect(screen.getByText('Principal')).toBeInTheDocument()
    expect(screen.getByText('Calle 18 # 25-30 · 99999')).toBeInTheDocument()
    expect(screen.getAllByRole('button', { name: 'Hacerla principal' })).toHaveLength(1)
  })

  it('sin direcciones lo dice, y agrega una nueva validando como el backend', async () => {
    mockedGet.mockResolvedValue([])
    renderWithProviders(<AddressesSection />)
    expect(await screen.findByText('Todavía no guardas ninguna dirección.')).toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: 'Agregar dirección' }))
    expect(screen.queryByText('Todavía no guardas ninguna dirección.')).not.toBeInTheDocument()

    fireEvent.change(screen.getByLabelText('Teléfono de quien recibe'), { target: { value: '12' } })
    fireEvent.click(screen.getByRole('button', { name: 'Guardar dirección' }))
    expect(await screen.findByText('Escribe quién recibe.')).toBeInTheDocument()
    expect(screen.getByText('Escribe un teléfono válido (7 a 15 dígitos)')).toBeInTheDocument()
    expect(screen.getByText('Elige un municipio de la lista.')).toBeInTheDocument()
    expect(screen.getByText('Escribe la dirección.')).toBeInTheDocument()
    expect(createAddress).not.toHaveBeenCalled()

    fireEvent.change(screen.getByLabelText('¿Quién recibe?'), { target: { value: ' Carmen ' } })
    fireEvent.change(screen.getByLabelText('Teléfono de quien recibe'), { target: { value: '' } })
    fireEvent.click(screen.getByRole('button', { name: 'Guardar dirección' }))
    expect(await screen.findByText('Escribe el teléfono de quien recibe.')).toBeInTheDocument()

    fireEvent.change(screen.getByLabelText('Teléfono de quien recibe'), { target: { value: '3001234567' } })
    await waitFor(() => expect(screen.getByRole('option', { name: 'Ipiales' })).toBeInTheDocument())
    fireEvent.change(screen.getByLabelText('Municipio'), { target: { value: '52356' } })
    fireEvent.change(screen.getByLabelText('Dirección'), { target: { value: 'Carrera 6 # 12-40' } })
    fireEvent.click(screen.getByRole('checkbox', { name: 'Usarla como dirección principal' }))
    vi.mocked(createAddress).mockResolvedValue(direccion())
    fireEvent.click(screen.getByRole('button', { name: 'Guardar dirección' }))
    await waitFor(() =>
      expect(createAddress).toHaveBeenCalledWith({
        recipient_name: 'Carmen',
        recipient_phone: '3001234567',
        municipality: '52356',
        address_line: 'Carrera 6 # 12-40',
        neighborhood: '',
        instructions: '',
        is_default: true,
      }),
    )
    expect(toast.success).toHaveBeenCalledWith('Guardamos tu dirección.')
    await waitFor(() => expect(screen.queryByRole('form', { name: 'Nueva dirección' })).not.toBeInTheDocument())
  })

  it('cancelar una dirección nueva cierra el formulario; mientras guarda, el botón lo dice', async () => {
    mockedGet.mockResolvedValue([direccion()])
    vi.mocked(updateAddress).mockReturnValue(new Promise(() => {}))
    renderWithProviders(<AddressesSection />)
    fireEvent.click(await screen.findByRole('button', { name: 'Agregar dirección' }))
    fireEvent.click(within(screen.getByRole('form', { name: 'Nueva dirección' })).getByRole('button', { name: 'Cancelar' }))
    expect(screen.queryByRole('form', { name: 'Nueva dirección' })).not.toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: 'Editar' }))
    await waitFor(() => expect(screen.getByLabelText('Municipio')).toHaveValue('52001'))
    fireEvent.click(screen.getByRole('button', { name: 'Guardar dirección' }))
    expect(await screen.findByRole('button', { name: 'Guardando…' })).toBeDisabled()
  })

  it('el departamento cambia la lista de municipios y borra el elegido', async () => {
    mockedGet.mockResolvedValue([])
    renderWithProviders(<AddressesSection />)
    fireEvent.click(await screen.findByRole('button', { name: 'Agregar dirección' }))
    await waitFor(() => expect(screen.getByLabelText('Departamento')).toHaveValue('52'))
    fireEvent.change(screen.getByLabelText('Municipio'), { target: { value: '52001' } })
    fireEvent.change(screen.getByLabelText('Departamento'), { target: { value: '05' } })
    expect(screen.getByLabelText('Municipio')).toHaveValue('')
    expect(screen.getByRole('option', { name: 'Medellín' })).toBeInTheDocument()
    fireEvent.change(screen.getByLabelText('Departamento'), { target: { value: '' } })
    expect(screen.getByLabelText('Municipio')).toBeDisabled()
  })

  it('edita una dirección con sus datos y la guarda', async () => {
    mockedGet.mockResolvedValue([direccion()])
    vi.mocked(updateAddress).mockResolvedValue(direccion())
    renderWithProviders(<AddressesSection />)
    fireEvent.click(await screen.findByRole('button', { name: 'Editar' }))
    const form = screen.getByRole('form', { name: 'Editar dirección' })
    expect(within(form).getByLabelText('¿Quién recibe?')).toHaveValue('Carmen')
    await waitFor(() => expect(within(form).getByLabelText('Municipio')).toHaveValue('52001'))
    fireEvent.change(within(form).getByLabelText('Barrio (opcional)'), { target: { value: 'Las Cuadras' } })
    fireEvent.click(within(form).getByRole('button', { name: 'Guardar dirección' }))
    await waitFor(() => expect(updateAddress).toHaveBeenCalledWith('d1', expect.objectContaining({ neighborhood: 'Las Cuadras' })))
    expect(toast.success).toHaveBeenCalledWith('Guardamos los cambios de la dirección.')
    await waitFor(() => expect(screen.queryByRole('form', { name: 'Editar dirección' })).not.toBeInTheDocument())

    fireEvent.click(screen.getByRole('button', { name: 'Editar' }))
    fireEvent.click(screen.getByRole('button', { name: 'Cancelar' }))
    expect(screen.queryByRole('form', { name: 'Editar dirección' })).not.toBeInTheDocument()
  })

  it('hace principal otra dirección y, si el servidor rechaza, lo avisa', async () => {
    mockedGet.mockResolvedValue([direccion({ is_default: false })])
    vi.mocked(updateAddress).mockResolvedValueOnce(direccion()).mockRejectedValueOnce(new Error('Sin red'))
    renderWithProviders(<AddressesSection />)
    fireEvent.click(await screen.findByRole('button', { name: 'Hacerla principal' }))
    await waitFor(() => expect(updateAddress).toHaveBeenCalledWith('d1', { is_default: true }))
    await waitFor(() => expect(screen.getByRole('button', { name: 'Hacerla principal' })).toBeEnabled())
    fireEvent.click(screen.getByRole('button', { name: 'Hacerla principal' }))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('Sin red'))
  })

  it('borra solo después de confirmar; si falla al guardar, lo avisa', async () => {
    mockedGet.mockResolvedValue([direccion()])
    vi.mocked(deleteAddress).mockResolvedValue()
    renderWithProviders(<AddressesSection />)
    fireEvent.click(await screen.findByRole('button', { name: 'Borrar' }))
    expect(screen.getByText('¿Borrar esta dirección?')).toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: 'Cancelar' }))
    expect(deleteAddress).not.toHaveBeenCalled()

    fireEvent.click(screen.getByRole('button', { name: 'Borrar' }))
    const dialogo = screen.getByRole('alertdialog')
    fireEvent.click(within(dialogo).getByRole('button', { name: 'Borrar' }))
    await waitFor(() => expect(deleteAddress).toHaveBeenCalledWith('d1'))
    expect(toast.success).toHaveBeenCalledWith('Borramos la dirección.')

    vi.mocked(updateAddress).mockRejectedValue(new Error('Puedes guardar hasta 10 direcciones.'))
    fireEvent.click(screen.getByRole('button', { name: 'Editar' }))
    fireEvent.click(screen.getByRole('button', { name: 'Guardar dirección' }))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('Puedes guardar hasta 10 direcciones.'))
  })
})
