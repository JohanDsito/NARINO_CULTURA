import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest'
import { fireEvent, screen, waitFor, within } from '@testing-library/react'
import { AxiosError, type AxiosResponse } from 'axios'
import { toast } from 'sonner'

import { deleteAdminArtwork, getAllArtworks, getPendingArtworks, markPilotTestArtwork, moderateArtwork } from '@/api/admin.api'
import AdminArtworksPage from '@/pages/admin/AdminArtworksPage'
import { makeArtwork } from '@/test/fixtures'
import { renderWithProviders } from '@/test/render'

vi.mock('@/api/admin.api', () => ({
  getPendingArtworks: vi.fn(),
  getAllArtworks: vi.fn(),
  moderateArtwork: vi.fn(),
  deleteAdminArtwork: vi.fn(),
  markPilotTestArtwork: vi.fn(),
}))
vi.mock('@/api/shipping.api', () => ({ getSellersMissingData: vi.fn().mockResolvedValue([]) }))
vi.mock('sonner', () => ({ toast: { error: vi.fn(), success: vi.fn() } }))

const mockedPending = vi.mocked(getPendingArtworks)
const mockedAll = vi.mocked(getAllArtworks)
const mockedModerate = vi.mocked(moderateArtwork)
const mockedDelete = vi.mocked(deleteAdminArtwork)
const mockedPilotTest = vi.mocked(markPilotTestArtwork)

const PENDING = { id: 'p1', title: 'Pendiente uno', artist_slug: 'ana', price: '1000', created_at: '' }

const enDialogo = async (nombre: string) =>
  fireEvent.click(within(await screen.findByRole('alertdialog')).getByRole('button', { name: nombre }))

describe('AdminArtworksPage', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    mockedPending.mockResolvedValue([PENDING])
    mockedAll.mockResolvedValue([
      makeArtwork({ id: 'a1', title: 'Con principal' }),
      makeArtwork({ id: 'a2', title: 'Con galería', main_image_url: '', category_detail: null, images: [{ id: 'i', image_url: 'https://img.test/g.jpg', order: 0 }] }),
      makeArtwork({ id: 'a3', title: 'Sin imagen', main_image_url: '', images: [] }),
    ])
  })
  afterEach(() => vi.restoreAllMocks())

  it('pestaña de pendientes: resumen, contador, artista y acciones de moderación', async () => {
    renderWithProviders(<AdminArtworksPage />)
    expect(await screen.findByText('Pendiente uno')).toBeInTheDocument()
    expect(screen.getByText('1 obra pendiente de revisión')).toBeInTheDocument()
    expect(screen.getByText('ana')).toBeInTheDocument()
    expect(screen.getByRole('button', { name: /Aprobar/ })).toBeInTheDocument()
    expect(screen.getByRole('button', { name: /Rechazar/ })).toBeInTheDocument()
  })

  it('aprueba una obra pendiente con aviso', async () => {
    mockedModerate.mockResolvedValue({ detail: 'Obra moderada.' })
    renderWithProviders(<AdminArtworksPage />)
    fireEvent.click(await screen.findByRole('button', { name: /Aprobar/ }))
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Obra aprobada'))
    expect(mockedModerate).toHaveBeenCalledWith('p1', { status: 'DISPONIBLE', reason: undefined })
  })

  it('rechazar pide el motivo que le llega al artista; sin motivo no deja confirmar', async () => {
    mockedModerate.mockResolvedValue({ detail: 'Obra moderada.' })
    renderWithProviders(<AdminArtworksPage />)
    fireEvent.click(await screen.findByRole('button', { name: /Rechazar/ }))
    const dialogo = await screen.findByRole('alertdialog', { name: 'Rechazar obra' })
    expect(dialogo).toHaveTextContent('La obra Pendiente uno no se publicará. Al artista le llega este motivo:')
    const motivo = within(dialogo).getByLabelText('Motivo del rechazo')
    expect(motivo).toHaveValue('No cumple los requisitos')
    fireEvent.change(motivo, { target: { value: '   ' } })
    expect(within(dialogo).getByRole('button', { name: 'Rechazar' })).toBeDisabled()
    fireEvent.change(motivo, { target: { value: '  Las fotos están borrosas  ' } })
    await enDialogo('Rechazar')
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Obra rechazada; le avisamos al artista con el motivo.'))
    expect(mockedModerate).toHaveBeenLastCalledWith('p1', { status: 'INACTIVA', reason: 'Las fotos están borrosas' })
    await waitFor(() => expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument())

    // Al volver a abrir, el motivo empieza de nuevo con el texto sugerido
    fireEvent.click(screen.getByRole('button', { name: /Rechazar/ }))
    expect(within(await screen.findByRole('alertdialog')).getByLabelText('Motivo del rechazo')).toHaveValue('No cumple los requisitos')
  })

  it('si la moderación falla avisa', async () => {
    mockedModerate.mockRejectedValue(new Error('x'))
    renderWithProviders(<AdminArtworksPage />)
    fireEvent.click(await screen.findByRole('button', { name: /Aprobar/ }))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('No se pudo procesar la acción'))
  })

  it('pestaña de todas: plural, imágenes, categoría y estado; sin acciones de moderación', async () => {
    renderWithProviders(<AdminArtworksPage />)
    await screen.findByText('Pendiente uno')
    fireEvent.click(screen.getByRole('button', { name: /Todas las obras/ }))
    expect(await screen.findByText('Con principal')).toBeInTheDocument()
    expect(screen.getByText('3 obras en la plataforma')).toBeInTheDocument()
    expect(screen.getByAltText('Con galería')).toHaveAttribute('src', 'https://img.test/g.jpg')
    expect(screen.queryByAltText('Sin imagen')).not.toBeInTheDocument()
    expect(screen.getAllByText('Pintura')).toHaveLength(2)
    expect(screen.getAllByText('Disponible')).toHaveLength(3)
    expect(screen.queryByRole('button', { name: /Aprobar/ })).not.toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: /Pendientes de moderación/ }))
    expect(await screen.findByText('Pendiente uno')).toBeInTheDocument()
  })

  it('"Ver" es un enlace a la obra que abre otra pestaña', async () => {
    renderWithProviders(<AdminArtworksPage />)
    const ver = (await screen.findByText('Ver')).closest('a')!
    expect(ver).toHaveAttribute('href', '/artworks/p1')
    expect(ver).toHaveAttribute('target', '_blank')
    expect(ver).toHaveAttribute('rel', 'noopener noreferrer')
  })

  it('eliminar pide confirmación en el diálogo; si se cancela no borra y si se acepta borra y avisa', async () => {
    mockedDelete.mockResolvedValue(undefined)
    renderWithProviders(<AdminArtworksPage />)
    fireEvent.click(await screen.findByRole('button', { name: /Eliminar/ }))
    const dialogo = await screen.findByRole('alertdialog', { name: 'Eliminar obra' })
    expect(dialogo).toHaveTextContent('¿Eliminar permanentemente Pendiente uno? Esta acción no se puede deshacer.')
    expect(within(dialogo).queryByLabelText('Motivo del rechazo')).not.toBeInTheDocument()
    await enDialogo('Cancelar')
    expect(mockedDelete).not.toHaveBeenCalled()

    fireEvent.click(await screen.findByRole('button', { name: /Eliminar/ }))
    await enDialogo('Eliminar')
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Obra eliminada.'))
    expect(mockedDelete.mock.calls[0][0]).toBe('p1')
  })

  it('mientras guarda, el diálogo dice "Guardando…"', async () => {
    mockedDelete.mockReturnValue(new Promise(() => {}))
    renderWithProviders(<AdminArtworksPage />)
    fireEvent.click(await screen.findByRole('button', { name: /Eliminar/ }))
    await enDialogo('Eliminar')
    expect(await within(screen.getByRole('alertdialog')).findByRole('button', { name: 'Guardando…' })).toBeDisabled()
  })

  it('con un pago en curso muestra el mensaje del servidor (409 temporal)', async () => {
    mockedDelete.mockRejectedValue(
      new AxiosError('x', 'ERR', undefined, undefined, {
        status: 409,
        data: { detail: 'Hay un pago en curso por una de las obras: no se puede eliminar todavía. Intenta de nuevo en unas horas.', code: 'payment_in_progress' },
      } as AxiosResponse),
    )
    renderWithProviders(<AdminArtworksPage />)
    fireEvent.click(await screen.findByRole('button', { name: /Eliminar/ }))
    await enDialogo('Eliminar')
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('Hay un pago en curso por una de las obras: no se puede eliminar todavía. Intenta de nuevo en unas horas.'))
  })

  it('si eliminar falla avisa', async () => {
    mockedDelete.mockRejectedValue(new Error('x'))
    renderWithProviders(<AdminArtworksPage />)
    fireEvent.click(await screen.findByRole('button', { name: /Eliminar/ }))
    await enDialogo('Eliminar')
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('No se pudo eliminar la obra.'))
  })

  it('vacíos de cada pestaña y plural de pendientes', async () => {
    mockedPending.mockResolvedValue([PENDING, { ...PENDING, id: 'p2' }])
    const { unmount } = renderWithProviders(<AdminArtworksPage />)
    expect(await screen.findByText('2 obras pendientes de revisión')).toBeInTheDocument()
    unmount()

    mockedPending.mockResolvedValue([])
    mockedAll.mockResolvedValue([])
    renderWithProviders(<AdminArtworksPage />)
    expect(await screen.findByText('No hay obras pendientes de moderación.')).toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: /Todas las obras/ }))
    expect(await screen.findByText('No hay obras registradas.')).toBeInTheDocument()
    expect(screen.getByText('0 obras en la plataforma')).toBeInTheDocument()
  })

  it('una sola obra en la plataforma usa el singular', async () => {
    mockedAll.mockResolvedValue([makeArtwork()])
    renderWithProviders(<AdminArtworksPage />)
    fireEvent.click(await screen.findByRole('button', { name: /Todas las obras/ }))
    expect(await screen.findByText('1 obra en la plataforma')).toBeInTheDocument()
  })

  it('pendientes: no ofrece marcar obras de prueba del piloto', async () => {
    renderWithProviders(<AdminArtworksPage />)
    await screen.findByText('Pendiente uno')
    expect(screen.queryByRole('button', { name: 'Marcar como obra de prueba' })).not.toBeInTheDocument()
  })

  describe('obras de prueba del piloto (V-0036)', () => {
    beforeEach(() => {
      mockedAll.mockResolvedValue([
        makeArtwork({ id: 'a1', title: 'Real' }),
        makeArtwork({ id: 'a2', title: 'De prueba', is_pilot_test: true }),
      ])
    })

    const enTodas = async () => {
      renderWithProviders(<AdminArtworksPage />)
      fireEvent.click(await screen.findByRole('button', { name: /Todas las obras/ }))
      await screen.findByText('De prueba')
    }

    it('marca la de prueba con su insignia y ofrece marcar o quitar', async () => {
      await enTodas()
      expect(screen.getAllByText('Obra de prueba del piloto')).toHaveLength(1)
      expect(screen.getAllByRole('button', { name: 'Marcar como obra de prueba' })).toHaveLength(1)
      expect(screen.getAllByRole('button', { name: 'Quitar de prueba' })).toHaveLength(1)
    })

    it('marcar una obra la vuelve de prueba y lo avisa', async () => {
      mockedPilotTest.mockResolvedValue({ id: 'a1', is_pilot_test: true })
      await enTodas()
      fireEvent.click(screen.getByRole('button', { name: 'Marcar como obra de prueba' }))
      await waitFor(() => expect(toast.success).toHaveBeenCalledWith('La obra quedó como obra de prueba del piloto.'))
      expect(mockedPilotTest).toHaveBeenCalledWith('a1', true)
    })

    it('quitar una obra de prueba lo avisa', async () => {
      mockedPilotTest.mockResolvedValue({ id: 'a2', is_pilot_test: false })
      await enTodas()
      fireEvent.click(screen.getByRole('button', { name: 'Quitar de prueba' }))
      await waitFor(() => expect(toast.success).toHaveBeenCalledWith('La obra ya no es de prueba del piloto.'))
      expect(mockedPilotTest).toHaveBeenCalledWith('a2', false)
    })

    it('si una orden por pagar la reserva muestra el mensaje del servidor (409)', async () => {
      mockedPilotTest.mockRejectedValue(
        new AxiosError('x', 'ERR', undefined, undefined, {
          status: 409,
          data: { detail: 'La obra está reservada en una orden por pagar: espera a que se pague o venza.' },
        } as AxiosResponse),
      )
      await enTodas()
      fireEvent.click(screen.getByRole('button', { name: 'Marcar como obra de prueba' }))
      await waitFor(() => expect(toast.error).toHaveBeenCalledWith('La obra está reservada en una orden por pagar: espera a que se pague o venza.'))
    })

    it('si falla sin mensaje del servidor avisa', async () => {
      mockedPilotTest.mockRejectedValue(new Error('x'))
      await enTodas()
      fireEvent.click(screen.getByRole('button', { name: 'Quitar de prueba' }))
      await waitFor(() => expect(toast.error).toHaveBeenCalledWith('No se pudo cambiar la obra.'))
    })
  })
})
