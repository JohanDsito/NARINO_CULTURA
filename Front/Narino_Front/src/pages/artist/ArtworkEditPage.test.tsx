import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest'
import { fireEvent, screen, waitFor } from '@testing-library/react'
import { toast } from 'sonner'

import { deleteArtwork, getArtworkById, getArtworkCategories, updateArtwork } from '@/api/artworks.api'
import { LARGO } from '@/constants/limites'
import ArtworkEditPage from '@/pages/artist/ArtworkEditPage'
import { makeArtwork } from '@/test/fixtures'
import { renderWithProviders } from '@/test/render'
import { findButton, getButton } from '@/test/queries'

vi.mock('@/api/artworks.api', () => ({
  getArtworkById: vi.fn(),
  updateArtwork: vi.fn(),
  deleteArtwork: vi.fn(),
  getArtworkCategories: vi.fn(),
}))
vi.mock('sonner', () => ({ toast: { error: vi.fn(), success: vi.fn() } }))

const mockedGet = vi.mocked(getArtworkById)
const mockedUpdate = vi.mocked(updateArtwork)
const mockedDelete = vi.mocked(deleteArtwork)
const mockedCategories = vi.mocked(getArtworkCategories)

function renderPage() {
  return renderWithProviders(<ArtworkEditPage />, { route: '/dashboard/artworks/art-1/edit', path: '/dashboard/artworks/:id/edit' })
}

/**
 * El formulario se pinta antes de que `reset` le ponga los datos de la obra.
 * Si la prueba edita el campo en ese instante, `fireEvent.change` con el mismo
 * valor ('' → '') no dispara nada, el formulario no queda "sucio" y el botón
 * sigue deshabilitado. Por eso se espera a que traiga los datos.
 */
async function tituloCargado() {
  const titulo = await screen.findByLabelText('Título *')
  await waitFor(() => expect(titulo).toHaveValue('Volcán Galeras'))
  return titulo
}

describe('ArtworkEditPage', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    mockedCategories.mockResolvedValue([{ id: 1, name: 'Pintura', slug: 'pintura' }])
    mockedGet.mockResolvedValue(makeArtwork())
  })
  afterEach(() => vi.restoreAllMocks())

  it('carga la obra en el formulario', async () => {
    renderPage()
    expect(screen.getByText('Cargando obra…')).toBeInTheDocument()
    expect(await tituloCargado()).toHaveValue('Volcán Galeras')
    expect(screen.getByLabelText('Descripción *')).toHaveValue('Óleo sobre lienzo')
    expect(screen.getByLabelText('Precio (COP)')).toHaveValue(350000)
    await waitFor(() => expect(screen.getByLabelText('Categoría')).toHaveValue('1'))
    expect(screen.getByLabelText('Técnica')).toHaveValue('Óleo')
    expect(screen.getByLabelText('Dimensiones')).toHaveValue('50x70')
    expect(screen.getByLabelText('Material')).toHaveValue('Lienzo')
    expect(mockedGet).toHaveBeenCalledWith('art-1')
    expect(getButton('Guardar cambios')).toBeDisabled()
  })

  it('una obra sin categoría deja el selector en "Sin categoría"', async () => {
    mockedGet.mockResolvedValue(makeArtwork({ category: null }))
    renderPage()
    await screen.findByLabelText('Título *')
    await waitFor(() => expect(screen.getByLabelText('Título *')).toHaveValue('Volcán Galeras'))
    expect(screen.getByLabelText('Categoría')).toHaveValue('')
  })

  it('guarda los cambios y vuelve a mis obras', async () => {
    mockedUpdate.mockResolvedValue(makeArtwork())
    renderPage()
    fireEvent.change(await tituloCargado(), { target: { value: 'Nuevo título' } })
    fireEvent.click(getButton('Guardar cambios'))
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Obra actualizada correctamente'))
    expect(mockedUpdate.mock.calls[0][0]).toBe('art-1')
    expect(mockedUpdate.mock.calls[0][1]).toMatchObject({ title: 'Nuevo título', category: 1, price: 350000 })
    expect(screen.getByTestId('location')).toHaveTextContent('/dashboard/artworks')
  })

  it('MO-EXP-02: una descripción anterior más larga que el límite se guarda entera, sin recortes', async () => {
    const larga = 'Ñ'.repeat(LARGO.descripcionObra + 300)
    mockedGet.mockResolvedValue(makeArtwork({ description: larga }))
    mockedUpdate.mockResolvedValue(makeArtwork())
    renderPage()
    fireEvent.change(await tituloCargado(), { target: { value: 'Nuevo título' } })
    expect(screen.getByLabelText(/Descripción/)).toHaveValue(larga)
    fireEvent.click(getButton('Guardar cambios'))
    await waitFor(() => expect(mockedUpdate).toHaveBeenCalledOnce())
    expect(mockedUpdate.mock.calls[0][1]).toMatchObject({ title: 'Nuevo título', description: larga })
  })

  it('sin categoría ni precio envía la categoría vacía como indefinida', async () => {
    mockedGet.mockResolvedValue(makeArtwork({ category: null }))
    mockedUpdate.mockResolvedValue(makeArtwork())
    renderPage()
    fireEvent.change(await tituloCargado(), { target: { value: 'Otro' } })
    fireEvent.change(screen.getByLabelText('Precio (COP)'), { target: { value: '' } })
    fireEvent.click(getButton('Guardar cambios'))
    await waitFor(() => expect(mockedUpdate).toHaveBeenCalled())
    expect(mockedUpdate.mock.calls[0][1]).toMatchObject({ title: 'Otro', category: undefined, price: undefined })
  })

  it('valida título y descripción', async () => {
    renderPage()
    fireEvent.change(await tituloCargado(), { target: { value: '' } })
    fireEvent.change(screen.getByLabelText('Descripción *'), { target: { value: 'corta' } })
    fireEvent.click(getButton('Guardar cambios'))
    expect(await screen.findByText('El título es requerido')).toBeInTheDocument()
    expect(screen.getByText('La descripción debe tener al menos 10 caracteres')).toBeInTheDocument()
    expect(mockedUpdate).not.toHaveBeenCalled()
  })

  it('si guardar falla avisa', async () => {
    mockedUpdate.mockRejectedValue(new Error('x'))
    renderPage()
    fireEvent.change(await tituloCargado(), { target: { value: 'Otro' } })
    fireEvent.click(getButton('Guardar cambios'))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('No se pudo actualizar la obra.'))
  })

  it('eliminar pide confirmación; al aceptar borra y vuelve a mis obras', async () => {
    mockedDelete.mockResolvedValue(undefined)
    const confirm = vi.spyOn(window, 'confirm').mockReturnValue(false)
    renderPage()
    const button = await findButton('Eliminar obra')
    fireEvent.click(button)
    expect(mockedDelete).not.toHaveBeenCalled()
    confirm.mockReturnValue(true)
    fireEvent.click(button)
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Obra eliminada'))
    expect(mockedDelete.mock.calls[0][0]).toBe('art-1')
    expect(screen.getByTestId('location')).toHaveTextContent('/dashboard/artworks')
  })

  it('si eliminar falla avisa', async () => {
    mockedDelete.mockRejectedValue(new Error('x'))
    vi.spyOn(window, 'confirm').mockReturnValue(true)
    renderPage()
    fireEvent.click(await findButton('Eliminar obra'))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('No se pudo eliminar la obra.'))
  })

  it('si la obra no carga muestra el formulario vacío con subtítulo vacío', async () => {
    mockedGet.mockRejectedValue(new Error('404'))
    renderPage()
    expect(await screen.findByLabelText('Título *')).toHaveValue('')
  })

  it('una imagen nueva de más de 10 MB no se sube; una que cumple, sí', async () => {
    mockedUpdate.mockResolvedValue(makeArtwork())
    renderPage()
    await tituloCargado()
    const imagen = screen.getByLabelText('Cambiar imagen principal')
    expect(imagen).toHaveAccessibleDescription('JPEG, PNG, WebP o HEIC, de hasta 10 MB.')

    const grande = new File(['x'], 'grande.jpg', { type: 'image/jpeg' })
    Object.defineProperty(grande, 'size', { value: 10 * 1024 * 1024 + 1 })
    fireEvent.change(imagen, { target: { files: [grande] } })
    fireEvent.click(getButton('Guardar cambios'))
    expect(await screen.findByText('La imagen no puede pesar más de 10 MB.')).toBeInTheDocument()
    expect(mockedUpdate).not.toHaveBeenCalled()

    const foto = new File(['x'], 'obra.heic', { type: 'image/heic' })
    fireEvent.change(imagen, { target: { files: [foto] } })
    fireEvent.click(getButton('Guardar cambios'))
    await waitFor(() => expect(mockedUpdate).toHaveBeenCalledWith('art-1', expect.objectContaining({ main_image: foto }), expect.anything()))
  })

  it('carga las medidas guardadas y manda las que cambian; una que se borra va vacía (V-0037)', async () => {
    mockedGet.mockResolvedValue(makeArtwork({ height_cm: '60.0', width_cm: '40.5', weight_kg: null, is_fragile: true }))
    mockedUpdate.mockResolvedValue(makeArtwork())
    renderPage()
    await tituloCargado()
    await waitFor(() => expect(screen.getByLabelText('Alto (cm)')).toHaveValue('60'))
    expect(screen.getByLabelText('Ancho (cm)')).toHaveValue('40,5')
    expect(screen.getByRole('checkbox', { name: /Es frágil/ })).toBeChecked()
    fireEvent.change(screen.getByLabelText('Ancho (cm)'), { target: { value: '' } })
    fireEvent.click(getButton('Guardar cambios'))
    await waitFor(() => expect(mockedUpdate).toHaveBeenCalled())
    expect(mockedUpdate.mock.calls[0][1]).not.toHaveProperty('height_cm')
    expect(mockedUpdate.mock.calls[0][2]).toEqual({ height_cm: '60', width_cm: null, depth_cm: null, weight_kg: null, is_fragile: true })
  })
})
