import { describe, it, expect, vi, beforeEach } from 'vitest'
import { fireEvent, screen, waitFor } from '@testing-library/react'
import { toast } from 'sonner'

import { getMyPayoutAccount, saveMyPayoutAccount, type PayoutAccount } from '@/api/payouts.api'
import { PayoutAccountForm } from '@/components/artist/payout-account-form'
import { renderWithProviders } from '@/test/render'

vi.mock('@/api/payouts.api', () => ({ getMyPayoutAccount: vi.fn(), saveMyPayoutAccount: vi.fn() }))
vi.mock('sonner', () => ({ toast: { success: vi.fn(), error: vi.fn() } }))
const mockedGet = vi.mocked(getMyPayoutAccount)
const mockedSave = vi.mocked(saveMyPayoutAccount)

const banco: PayoutAccount = {
  holder_name: 'Ana Pérez',
  document_type: 'CC',
  document_number: '1085123456',
  method: 'BANCO',
  bank_name: 'Bancolombia',
  account_type: 'AHORROS',
  account_number: '0012345678',
  nequi_phone: '',
}

const cambiar = (etiqueta: string, value: string) => fireEvent.change(screen.getByLabelText(etiqueta), { target: { value } })
const guardar = () => fireEvent.click(screen.getByRole('button', { name: 'Guardar datos de pago' }))

describe('PayoutAccountForm («Datos de pago»)', () => {
  beforeEach(() => vi.clearAllMocks())

  it('carga los datos guardados y los vuelve a guardar', async () => {
    mockedGet.mockResolvedValue(banco)
    mockedSave.mockResolvedValue(banco)
    renderWithProviders(<PayoutAccountForm />)
    expect(await screen.findByLabelText('Titular')).toHaveValue('Ana Pérez')
    expect(screen.getByLabelText('Número de cuenta')).toHaveValue('0012345678')
    guardar()
    await waitFor(() => expect(mockedSave).toHaveBeenCalledWith(banco))
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Guardamos tus datos de pago.'))
  })

  it('sin datos todavía, valida cada campo de la cuenta bancaria con los mensajes del servidor', async () => {
    mockedGet.mockResolvedValue(null)
    renderWithProviders(<PayoutAccountForm />)
    await screen.findByLabelText('Titular')
    cambiar('Número de documento', '12.345')
    cambiar('Número de cuenta', '12-34')
    guardar()
    expect(await screen.findByText('Escribe el nombre del titular.')).toBeInTheDocument()
    expect(screen.getByText(/sin espacios ni puntos/)).toBeInTheDocument()
    expect(screen.getByText('Escribe el banco.')).toBeInTheDocument()
    expect(screen.getByText('Elige si la cuenta es de ahorros o corriente.')).toBeInTheDocument()
    expect(screen.getByText('Escribe el número de cuenta, solo dígitos (6 a 20).')).toBeInTheDocument()
    expect(mockedSave).not.toHaveBeenCalled()
  })

  it('con Nequi pide solo el celular, y lo valida', async () => {
    mockedGet.mockResolvedValue(null)
    mockedSave.mockResolvedValue({ ...banco, method: 'NEQUI' })
    renderWithProviders(<PayoutAccountForm />)
    await screen.findByLabelText('Titular')
    cambiar('Titular', 'Ana')
    cambiar('Número de documento', '1085123456')
    cambiar('¿Dónde recibes el pago?', 'NEQUI')
    expect(screen.queryByLabelText('Banco')).not.toBeInTheDocument()
    cambiar('Celular de Nequi', '2001234567')
    guardar()
    expect(await screen.findByText('Escribe el celular de Nequi: 10 dígitos, empieza por 3.')).toBeInTheDocument()
    cambiar('Celular de Nequi', '3001234567')
    guardar()
    await waitFor(() => expect(mockedSave).toHaveBeenCalledWith(expect.objectContaining({ method: 'NEQUI', nequi_phone: '3001234567' })))
  })

  it('si el servidor rechaza, muestra su mensaje', async () => {
    mockedGet.mockResolvedValue(banco)
    mockedSave.mockRejectedValue(new Error('No tienes perfil de artista.'))
    renderWithProviders(<PayoutAccountForm />)
    await screen.findByDisplayValue('Ana Pérez')
    guardar()
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('No tienes perfil de artista.'))
  })

  it('mientras guarda, el botón lo dice y no se puede volver a enviar', async () => {
    mockedGet.mockResolvedValue(banco)
    mockedSave.mockReturnValue(new Promise(() => {}))
    renderWithProviders(<PayoutAccountForm />)
    await screen.findByDisplayValue('Ana Pérez')
    guardar()
    expect(await screen.findByRole('button', { name: 'Guardando…' })).toBeDisabled()
  })
})
