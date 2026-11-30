import { beforeEach, describe, expect, it, vi } from 'vitest'
import { fireEvent, screen, waitFor } from '@testing-library/react'
import { AxiosError, type AxiosResponse } from 'axios'
import { toast } from 'sonner'

import { addMusicianReview, getMusicianReviews } from '@/api/musicians.api'
import { MusicianReviews } from '@/components/musician/musician-reviews'
import { useAuthStore } from '@/store/authStore'
import { renderWithProviders } from '@/test/render'
import { getButton } from '@/test/queries'
import type { MusicianReview } from '@/types'

vi.mock('@/api/musicians.api', () => ({ getMusicianReviews: vi.fn(), addMusicianReview: vi.fn() }))
vi.mock('sonner', () => ({ toast: { success: vi.fn(), error: vi.fn() } }))

const mockedList = vi.mocked(getMusicianReviews)
const mockedAdd = vi.mocked(addMusicianReview)

function review(id: string, extra: Partial<MusicianReview> = {}): MusicianReview {
  return {
    id,
    musician: 'm1',
    reviewer: `u${id}`,
    reviewer_name: `Persona ${id}`,
    is_mine: false,
    rating: 4,
    comment: '',
    created_at: '2030-03-10T15:00:00Z',
    ...extra,
  }
}

const renderReviews = (average?: number | null) =>
  renderWithProviders(<MusicianReviews slug="los-andes" musicianName="Los Andes" average={average} />)

beforeEach(() => {
  vi.clearAllMocks()
  useAuthStore.setState({ isAuthenticated: true })
  mockedList.mockResolvedValue([])
})

describe('MusicianReviews', () => {
  it('sin reseñas lo dice y ofrece escribir una', async () => {
    renderReviews()
    expect(screen.getByText('Cargando reseñas…')).toBeInTheDocument()
    expect(await screen.findByText('Sin reseñas todavía')).toBeInTheDocument()
    expect(getButton('Escribir una reseña')).toBeEnabled()
    expect(mockedList).toHaveBeenCalledWith('los-andes')
  })

  it('muestra el promedio con coma, el total y cada reseña con sus estrellas, nombre, fecha y comentario', async () => {
    mockedList.mockResolvedValue([review('1', { rating: 5, comment: 'Gran concierto' }), review('2', { rating: 3 })])
    renderReviews(4)
    expect(await screen.findByText('★ 4,0 · 2 reseñas')).toBeInTheDocument()
    expect(screen.getByRole('img', { name: '5 de 5 estrellas' })).toBeInTheDocument()
    expect(screen.getByRole('img', { name: '3 de 5 estrellas' })).toBeInTheDocument()
    expect(screen.getByText('Persona 1')).toBeInTheDocument()
    expect(screen.getByText('Gran concierto')).toBeInTheDocument()
    expect(screen.getAllByText('10 de marzo 2030')).toHaveLength(2)
  })

  it('con una sola reseña y sin promedio dice "1 reseña"', async () => {
    mockedList.mockResolvedValue([review('1')])
    renderReviews(null)
    expect(await screen.findByText('1 reseña')).toBeInTheDocument()
  })

  it('si ya dejé mi reseña la marca como mía y no ofrece escribir otra', async () => {
    mockedList.mockResolvedValue([review('1', { is_mine: true, reviewer_name: 'Ana P.' })])
    renderReviews(4)
    expect(await screen.findByText('Ana P. (tú)')).toBeInTheDocument()
    expect(screen.queryByText('Escribir una reseña')).not.toBeInTheDocument()
  })

  it('sin sesión no ofrece escribir', async () => {
    useAuthStore.setState({ isAuthenticated: false })
    renderReviews()
    await screen.findByText('Sin reseñas todavía')
    expect(screen.queryByText('Escribir una reseña')).not.toBeInTheDocument()
  })

  it('si no carga, lo dice y "Reintentar" vuelve a pedir', async () => {
    mockedList.mockRejectedValueOnce(new Error('500'))
    renderReviews()
    expect(await screen.findByText('No pudimos cargar las reseñas')).toBeInTheDocument()
    expect(screen.queryByText('Escribir una reseña')).not.toBeInTheDocument()
    fireEvent.click(getButton('Reintentar'))
    expect(await screen.findByText('Sin reseñas todavía')).toBeInTheDocument()
  })

  describe('escribir una reseña', () => {
    async function openForm() {
      renderReviews()
      fireEvent.click(await screen.findByText('Escribir una reseña'))
      expect(screen.getByText('Reseña para Los Andes')).toBeInTheDocument()
      expect(screen.queryByText('Escribir una reseña')).not.toBeInTheDocument()
    }

    it('sin estrellas pide elegirlas y no envía', async () => {
      await openForm()
      fireEvent.click(getButton('Publicar reseña'))
      expect(screen.getByRole('alert')).toHaveTextContent('Elige de 1 a 5 estrellas.')
      expect(mockedAdd).not.toHaveBeenCalled()
    })

    it('publica las estrellas y el comentario recortado, agradece y cierra el formulario', async () => {
      mockedAdd.mockResolvedValue(review('9'))
      await openForm()
      fireEvent.click(screen.getByLabelText('1 estrella'))
      fireEvent.click(screen.getByLabelText('4 estrellas'))
      expect(screen.getByLabelText('4 estrellas')).toHaveAttribute('aria-pressed', 'true')
      expect(screen.getByLabelText('1 estrella')).toHaveAttribute('aria-pressed', 'false')
      fireEvent.change(screen.getByLabelText('Cuéntanos tu experiencia (opcional)'), { target: { value: '  Muy buena  ' } })
      fireEvent.click(getButton('Publicar reseña'))
      await waitFor(() => expect(toast.success).toHaveBeenCalledWith('¡Gracias por tu reseña!'))
      expect(mockedAdd).toHaveBeenCalledWith('los-andes', { rating: 4, comment: 'Muy buena' })
      expect(screen.queryByText('Reseña para Los Andes')).not.toBeInTheDocument()
      await waitFor(() => expect(mockedList).toHaveBeenCalledTimes(2))
    })

    it('muestra el mensaje del servidor (por ejemplo, reseñar el propio perfil)', async () => {
      mockedAdd.mockRejectedValue(
        new AxiosError('400', '400', undefined, undefined, {
          status: 400,
          data: { non_field_errors: ['No puedes reseñar tu propio perfil.'] },
        } as AxiosResponse),
      )
      await openForm()
      fireEvent.click(screen.getByLabelText('5 estrellas'))
      fireEvent.click(getButton('Publicar reseña'))
      expect(await screen.findByRole('alert')).toHaveTextContent('No puedes reseñar tu propio perfil.')
    })

    it('"Cancelar" cierra el formulario sin enviar', async () => {
      await openForm()
      fireEvent.click(getButton('Cancelar'))
      expect(screen.queryByText('Reseña para Los Andes')).not.toBeInTheDocument()
      expect(mockedAdd).not.toHaveBeenCalled()
    })
  })
})
