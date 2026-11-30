import { describe, it, expect, vi, beforeEach } from 'vitest'
import { fireEvent, screen, waitFor, within } from '@testing-library/react'
import { toast } from 'sonner'

import {
  deletePortfolioItem,
  listMyPortfolio,
  reorderPortfolio,
  updatePortfolioItem,
  uploadPortfolioItem,
  type PortfolioItem,
} from '@/api/portfolio.api'
import ArtistPortfolioPage from '@/pages/artist/ArtistPortfolioPage'
import { renderWithProviders } from '@/test/render'
import { getButton } from '@/test/queries'

vi.mock('@/api/portfolio.api', () => ({
  listMyPortfolio: vi.fn(),
  uploadPortfolioItem: vi.fn(),
  updatePortfolioItem: vi.fn(),
  deletePortfolioItem: vi.fn(),
  reorderPortfolio: vi.fn(),
}))
vi.mock('sonner', () => ({ toast: { error: vi.fn(), success: vi.fn() } }))

const mockedList = vi.mocked(listMyPortfolio)
const mockedUpload = vi.mocked(uploadPortfolioItem)
const mockedUpdate = vi.mocked(updatePortfolioItem)
const mockedDelete = vi.mocked(deletePortfolioItem)
const mockedReorder = vi.mocked(reorderPortfolio)

function elemento(overrides: Partial<PortfolioItem> = {}): PortfolioItem {
  return {
    id: 'p1',
    kind: 'IMAGEN',
    title: 'Mural del Carnaval',
    description: 'Pasto, 2025',
    position: 0,
    media_url: 'https://img.test/mural.jpg',
    created_at: '',
    updated_at: '',
    ...overrides,
  }
}
const MURAL = elemento()
const TALLER = elemento({ id: 'p2', kind: 'VIDEO', title: 'Taller en vivo', description: '', position: 1, media_url: 'https://img.test/t.mp4' })

function errorDelServidor(detail: string) {
  return { isAxiosError: true, response: { status: 400, data: { detail } } }
}

function renderPage() {
  return renderWithProviders(<ArtistPortfolioPage />)
}

function elegirArchivo(file: File) {
  fireEvent.change(screen.getByLabelText('Archivo'), { target: { files: [file] } })
}

describe('ArtistPortfolioPage', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    mockedList.mockResolvedValue([MURAL, TALLER])
  })

  it('carga y luego dice que todavía no hay fotos ni videos', async () => {
    mockedList.mockResolvedValue([])
    renderPage()
    expect(screen.getByText('Cargando tus fotos y videos…')).toBeInTheDocument()
    expect(await screen.findByText('Todavía no has subido fotos ni videos.')).toBeInTheDocument()
  })

  it('si no carga, lo dice', async () => {
    mockedList.mockRejectedValue(new Error('caída'))
    renderPage()
    expect(await screen.findByText('No pudimos cargar tus fotos y videos. Recarga la página.')).toBeInTheDocument()
  })

  it('muestra cada elemento con su tipo y solo deja mover lo que se puede mover', async () => {
    renderPage()
    expect(await screen.findByText('Mural del Carnaval')).toBeInTheDocument()
    expect(screen.getByText('Foto')).toBeInTheDocument()
    expect(screen.getByText('Video')).toBeInTheDocument()
    expect(screen.getByText('Pasto, 2025')).toBeInTheDocument()
    expect(screen.getByRole('img', { name: 'Mural del Carnaval' })).toHaveAttribute('src', MURAL.media_url)
    expect(screen.getByLabelText('Taller en vivo')).toHaveAttribute('src', TALLER.media_url)
    expect(screen.getByRole('button', { name: 'Subir «Mural del Carnaval»' })).toBeDisabled()
    expect(screen.getByRole('button', { name: 'Bajar «Mural del Carnaval»' })).toBeEnabled()
    expect(screen.getByRole('button', { name: 'Bajar «Taller en vivo»' })).toBeDisabled()
  })

  describe('subir', () => {
    it('sin archivo ni título marca los dos campos y no llama al servidor', async () => {
      renderPage()
      await screen.findByText('Mural del Carnaval')
      fireEvent.click(getButton('Subir'))
      expect(await screen.findByText('Elige una foto o un video.')).toBeInTheDocument()
      expect(screen.getByText('Escribe un título.')).toBeInTheDocument()
      expect(mockedUpload).not.toHaveBeenCalled()
    })

    it('si se cancela la elección del archivo, vuelve a pedirlo', async () => {
      renderPage()
      await screen.findByText('Mural del Carnaval')
      elegirArchivo(new File(['x'], 'a.png', { type: 'image/png' }))
      fireEvent.change(screen.getByLabelText('Archivo'), { target: { files: [] } })
      fireEvent.change(screen.getByLabelText('Título'), { target: { value: 'Algo' } })
      fireEvent.click(getButton('Subir'))
      expect(await screen.findByText('Elige una foto o un video.')).toBeInTheDocument()
      expect(mockedUpload).not.toHaveBeenCalled()
    })

    it('un formato que no sirve se avisa antes de subir', async () => {
      renderPage()
      await screen.findByText('Mural del Carnaval')
      elegirArchivo(new File(['%PDF'], 'cv.pdf', { type: 'application/pdf' }))
      fireEvent.change(screen.getByLabelText('Título'), { target: { value: 'CV' } })
      fireEvent.click(getButton('Subir'))
      expect(
        await screen.findByText('El archivo debe ser una imagen (JPEG, PNG, WebP o HEIC) o un video (MP4, MOV o WebM).'),
      ).toBeInTheDocument()
      expect(mockedUpload).not.toHaveBeenCalled()
    })

    it('sube la foto con su título y descripción, avisa y deja el formulario vacío', async () => {
      mockedUpload.mockResolvedValue(elemento({ id: 'p3', title: 'Retrato' }))
      renderPage()
      await screen.findByText('Mural del Carnaval')
      const file = new File(['x'], 'retrato.png', { type: 'image/png' })
      elegirArchivo(file)
      fireEvent.change(screen.getByLabelText('Título'), { target: { value: '  Retrato ' } })
      fireEvent.change(screen.getByLabelText('Descripción (opcional)'), { target: { value: ' Óleo ' } })
      fireEvent.click(getButton('Subir'))

      await waitFor(() => expect(mockedUpload).toHaveBeenCalledWith({ file, title: 'Retrato', description: 'Óleo' }))
      expect(toast.success).toHaveBeenCalledWith('Agregamos «Retrato» a tus fotos y videos.')
      await waitFor(() => expect(screen.getByLabelText('Título')).toHaveValue(''))
      expect(screen.getByLabelText('Descripción (opcional)')).toHaveValue('')
      expect((screen.getByLabelText('Archivo') as HTMLInputElement).files).toHaveLength(0)
      expect(mockedList).toHaveBeenCalledTimes(2)
    })

    it('mientras sube, el botón dice "Subiendo…" y no se puede volver a tocar', async () => {
      mockedUpload.mockReturnValue(new Promise(() => {}))
      renderPage()
      await screen.findByText('Mural del Carnaval')
      elegirArchivo(new File(['x'], 'a.png', { type: 'image/png' }))
      fireEvent.change(screen.getByLabelText('Título'), { target: { value: 'Algo' } })
      fireEvent.click(getButton('Subir'))
      expect(await screen.findByRole('button', { name: 'Subiendo…' })).toBeDisabled()
    })

    it('si el servidor rechaza, muestra el motivo y conserva lo escrito', async () => {
      mockedUpload.mockRejectedValue(errorDelServidor('Tu portafolio admite hasta 30 elementos.'))
      renderPage()
      await screen.findByText('Mural del Carnaval')
      elegirArchivo(new File(['x'], 'a.mp4', { type: 'video/mp4' }))
      fireEvent.change(screen.getByLabelText('Título'), { target: { value: 'Uno más' } })
      fireEvent.click(getButton('Subir'))

      await waitFor(() => expect(toast.error).toHaveBeenCalledWith('Tu portafolio admite hasta 30 elementos.'))
      expect(screen.getByLabelText('Título')).toHaveValue('Uno más')
    })
  })

  describe('editar', () => {
    function tarjeta(titulo: string) {
      return screen.getByRole('heading', { name: titulo }).closest('.space-y-3') as HTMLElement
    }

    it('guarda el título y la descripción nuevos', async () => {
      mockedUpdate.mockResolvedValue(elemento({ title: 'Mural restaurado' }))
      renderPage()
      await screen.findByText('Mural del Carnaval')
      fireEvent.click(within(tarjeta('Mural del Carnaval')).getByRole('button', { name: 'Editar' }))
      expect(screen.getByDisplayValue('Mural del Carnaval')).toBeInTheDocument()
      fireEvent.change(screen.getByDisplayValue('Mural del Carnaval'), { target: { value: ' Mural restaurado ' } })
      fireEvent.change(screen.getByDisplayValue('Pasto, 2025'), { target: { value: '' } })
      fireEvent.click(getButton('Guardar'))

      await waitFor(() =>
        expect(mockedUpdate).toHaveBeenCalledWith('p1', { title: 'Mural restaurado', description: '' }),
      )
      expect(toast.success).toHaveBeenCalledWith('Guardamos los cambios.')
      await waitFor(() => expect(screen.queryByRole('button', { name: 'Guardar' })).not.toBeInTheDocument())
    })

    it('sin título no guarda, y Cancelar deja todo como estaba', async () => {
      renderPage()
      await screen.findByText('Mural del Carnaval')
      fireEvent.click(within(tarjeta('Mural del Carnaval')).getByRole('button', { name: 'Editar' }))
      fireEvent.change(screen.getByDisplayValue('Mural del Carnaval'), { target: { value: '  ' } })
      fireEvent.click(getButton('Guardar'))
      expect(await screen.findByText('Escribe un título.')).toBeInTheDocument()
      expect(mockedUpdate).not.toHaveBeenCalled()

      fireEvent.click(getButton('Cancelar'))
      expect(screen.getByRole('heading', { name: 'Mural del Carnaval' })).toBeInTheDocument()
    })

    it('si el servidor rechaza, avisa y sigue editando', async () => {
      mockedUpdate.mockRejectedValue(errorDelServidor('Este campo no puede estar en blanco.'))
      renderPage()
      await screen.findByText('Mural del Carnaval')
      fireEvent.click(within(tarjeta('Mural del Carnaval')).getByRole('button', { name: 'Editar' }))
      fireEvent.click(getButton('Guardar'))

      await waitFor(() => expect(toast.error).toHaveBeenCalledWith('Este campo no puede estar en blanco.'))
      expect(getButton('Guardar')).toBeInTheDocument()
    })
  })

  describe('ordenar', () => {
    it('bajar el primero manda el orden nuevo y lo muestra', async () => {
      mockedReorder.mockResolvedValue([TALLER, MURAL])
      renderPage()
      await screen.findByText('Mural del Carnaval')
      fireEvent.click(screen.getByRole('button', { name: 'Bajar «Mural del Carnaval»' }))

      await waitFor(() => expect(mockedReorder).toHaveBeenCalledWith(['p2', 'p1']))
      await waitFor(() => expect(screen.getByRole('button', { name: 'Subir «Taller en vivo»' })).toBeDisabled())
      const titulos = screen.getAllByRole('heading', { level: 3 }).map((h) => h.textContent)
      expect(titulos).toEqual(['Taller en vivo', 'Mural del Carnaval'])
    })

    it('si no se puede guardar el orden, avisa y vuelve a cargar', async () => {
      mockedReorder.mockRejectedValue(errorDelServidor('Envía todos los elementos de tu portafolio, cada uno una vez.'))
      renderPage()
      await screen.findByText('Mural del Carnaval')
      fireEvent.click(screen.getByRole('button', { name: 'Subir «Taller en vivo»' }))

      await waitFor(() =>
        expect(toast.error).toHaveBeenCalledWith('Envía todos los elementos de tu portafolio, cada uno una vez.'),
      )
      await waitFor(() => expect(mockedList).toHaveBeenCalledTimes(2))
    })
  })

  describe('borrar', () => {
    it('pide confirmación y "Mantenerlo" no borra', async () => {
      renderPage()
      await screen.findByText('Mural del Carnaval')
      fireEvent.click(screen.getAllByRole('button', { name: 'Borrar' })[0])
      expect(await screen.findByText('«Mural del Carnaval» dejará de aparecer en tu perfil. No se puede deshacer.')).toBeInTheDocument()

      fireEvent.click(getButton('Mantenerlo'))
      await waitFor(() => expect(screen.queryByText('¿Borrar este elemento?')).not.toBeInTheDocument())
      expect(mockedDelete).not.toHaveBeenCalled()
    })

    it('al confirmar lo borra y avisa', async () => {
      mockedDelete.mockResolvedValue(undefined)
      renderPage()
      await screen.findByText('Mural del Carnaval')
      fireEvent.click(screen.getAllByRole('button', { name: 'Borrar' })[1])
      fireEvent.click(await screen.findByRole('button', { name: 'Sí, borrar' }))

      await waitFor(() => expect(mockedDelete).toHaveBeenCalledWith('p2'))
      expect(toast.success).toHaveBeenCalledWith('Borramos «Taller en vivo».')
      await waitFor(() => expect(screen.queryByText('¿Borrar este elemento?')).not.toBeInTheDocument())
    })

    it('si falla, cierra la confirmación y muestra el motivo', async () => {
      mockedDelete.mockRejectedValue(errorDelServidor('No encontrado.'))
      renderPage()
      await screen.findByText('Mural del Carnaval')
      fireEvent.click(screen.getAllByRole('button', { name: 'Borrar' })[0])
      fireEvent.click(await screen.findByRole('button', { name: 'Sí, borrar' }))

      await waitFor(() => expect(toast.error).toHaveBeenCalledWith('No encontrado.'))
      expect(screen.queryByText('¿Borrar este elemento?')).not.toBeInTheDocument()
    })
  })
})
