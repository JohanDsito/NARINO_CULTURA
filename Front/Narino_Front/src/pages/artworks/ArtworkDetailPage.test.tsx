import { describe, it, expect, vi, beforeEach } from 'vitest'
import { fireEvent, screen, waitFor } from '@testing-library/react'
import type { QueryClient } from '@tanstack/react-query'
import { AxiosError, type AxiosResponse } from 'axios'
import { toast } from 'sonner'

import { getArtistBySlug, getMyArtistProfile } from '@/api/artists.api'
import { aiEnhanceArtwork, decideAiSuggestion, getArtworkById } from '@/api/artworks.api'
import { addCartItem } from '@/api/marketplace.api'
import ArtworkDetailPage from '@/pages/artworks/ArtworkDetailPage'
import { useAuthStore } from '@/store/authStore'
import { useCartStore } from '@/store/cartStore'
import { makeArtwork } from '@/test/fixtures'
import { renderWithProviders } from '@/test/render'

vi.mock('@/api/artworks.api', () => ({ getArtworkById: vi.fn(), aiEnhanceArtwork: vi.fn(), decideAiSuggestion: vi.fn() }))
vi.mock('@/api/marketplace.api', () => ({ addCartItem: vi.fn() }))
vi.mock('@/api/artists.api', () => ({ getMyArtistProfile: vi.fn(), getArtistBySlug: vi.fn() }))
vi.mock('@/components/artworks/favorite-button', () => ({ FavoriteButton: () => <button>favorito</button> }))
vi.mock('sonner', () => ({ toast: { error: vi.fn(), success: vi.fn() } }))

const mockedArtistBySlug = vi.mocked(getArtistBySlug)
const mockedGet = vi.mocked(getArtworkById)
const mockedAdd = vi.mocked(addCartItem)
const mockedAi = vi.mocked(aiEnhanceArtwork)
const mockedDecide = vi.mocked(decideAiSuggestion)
const mockedMyProfile = vi.mocked(getMyArtistProfile)

/** Espera a que la consulta del perfil propio haya respondido, para verificar el botón con el dato ya comparado. */
async function profileLoaded(queryClient: QueryClient) {
  await waitFor(() => expect(queryClient.getQueryState(['artist-profile', 'me'])?.status).toBe('success'))
}

/** Sesión de artista; `profileId` es el id de su perfil de artista (la obra de prueba es de 'artist-1'). */
function signInArtist(profileId: string | null) {
  useAuthStore.setState({ isAuthenticated: true, user: { id: 'u-1', role: 'artist' } as never })
  mockedMyProfile.mockResolvedValue(profileId ? ({ id: profileId } as never) : null)
}

function renderPage() {
  return renderWithProviders(<ArtworkDetailPage />, { route: '/artworks/art-1', path: '/artworks/:id' })
}

describe('ArtworkDetailPage', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    useAuthStore.setState({ isAuthenticated: false, accessToken: null, refreshToken: null, user: null })
    useCartStore.setState({ items: [] })
    mockedGet.mockResolvedValue(makeArtwork())
  })

  it('muestra el detalle: título, precio, categoría, descripción y datos técnicos', async () => {
    mockedGet.mockResolvedValue(makeArtwork({ views_count: 12 }))
    renderPage()
    expect(await screen.findByRole('heading', { name: 'Volcán Galeras' })).toBeInTheDocument()
    expect(mockedGet).toHaveBeenCalledWith('art-1')
    expect(screen.getByText(/350\.000/)).toBeInTheDocument()
    expect(screen.getByText('Pintura')).toBeInTheDocument()
    // RF31: la categoría de la obra consultada se recuerda en el navegador
    expect(localStorage.getItem('nc_categorias_recientes')).toBe('[1]')
    expect(screen.getByText('Óleo sobre lienzo')).toBeInTheDocument()
    expect(screen.getByText('Óleo')).toBeInTheDocument()
    expect(screen.getByText('50x70')).toBeInTheDocument()
    expect(screen.getByText('Lienzo')).toBeInTheDocument()
    expect(screen.getByText('12 vistas')).toBeInTheDocument()
    expect(screen.getByRole('link', { name: /Catálogo/ })).toHaveAttribute('href', '/artworks')
    expect(screen.queryByText('Obra de prueba del piloto')).not.toBeInTheDocument()
  })

  it('una obra de prueba del piloto lo dice junto al estado (V-0036)', async () => {
    mockedGet.mockResolvedValue(makeArtwork({ is_pilot_test: true }))
    renderPage()
    expect(await screen.findByText('Obra de prueba del piloto')).toBeInTheDocument()
  })

  it('omite lo que la obra no tiene y en público nunca muestra la sugerida con IA', async () => {
    mockedGet.mockResolvedValue(
      makeArtwork({ technique: '', dimensions: '', material: '', description: '', ai_description: 'Texto de IA', category_detail: null }),
    )
    renderPage()
    await screen.findByText('Volcán Galeras', { selector: 'h1' })
    expect(screen.queryByText('Texto de IA')).not.toBeInTheDocument()
    expect(screen.queryByText('Técnica')).not.toBeInTheDocument()
    expect(screen.queryByText('Dimensiones')).not.toBeInTheDocument()
    expect(screen.queryByText('Material')).not.toBeInTheDocument()
    expect(screen.queryByText(/vistas/)).not.toBeInTheDocument()
  })

  it('sin descripción alguna no pinta el bloque de texto', async () => {
    mockedGet.mockResolvedValue(makeArtwork({ description: '', ai_description: '' }))
    renderPage()
    await screen.findByText('Volcán Galeras', { selector: 'h1' })
    expect(screen.queryByText('Óleo sobre lienzo')).not.toBeInTheDocument()
  })

  it('galería: ordena las imágenes y cambia la principal al elegir una miniatura', async () => {
    mockedGet.mockResolvedValue(
      makeArtwork({
        main_image_url: 'https://img.test/main.jpg',
        images: [
          { id: 'b', image_url: 'https://img.test/b.jpg', order: 2 },
          { id: 'a', image_url: 'https://img.test/a.jpg', order: 1 },
        ],
      }),
    )
    renderPage()
    await screen.findByText('Volcán Galeras', { selector: 'h1' })
    const thumbs = screen.getAllByRole('button').filter((b) => b.querySelector('img[alt=""]'))
    expect(thumbs.map((b) => b.querySelector('img')!.getAttribute('src'))).toEqual([
      'https://img.test/main.jpg',
      'https://img.test/a.jpg',
      'https://img.test/b.jpg',
    ])
    fireEvent.click(thumbs[2])
    expect(screen.getByRole('img', { name: 'Volcán Galeras' })).toHaveAttribute('src', 'https://img.test/b.jpg')
  })

  it('muestra cargando y luego el error cuando la obra no existe', async () => {
    mockedGet.mockRejectedValue(new Error('404'))
    renderPage()
    expect(screen.getByText('Cargando obra…')).toBeInTheDocument()
    expect(await screen.findByText('No se encontró esta obra.')).toBeInTheDocument()
    expect(screen.getByRole('link', { name: '← Volver al catálogo' })).toHaveAttribute('href', '/artworks')
  })

  it('invitado: agrega la obra al carrito local con su imagen principal', async () => {
    renderPage()
    fireEvent.click(await screen.findByRole('button', { name: /Agregar al carrito/ }))
    expect(useCartStore.getState().items).toEqual([
      expect.objectContaining({ artwork_id: 'art-1', title: 'Volcán Galeras', price: 350000, image: 'https://img.test/volcan.jpg', artist_name: 'Ana Barniz' }),
    ])
    expect(toast.success).toHaveBeenCalledWith('Obra agregada al carrito')
    expect(mockedAdd).not.toHaveBeenCalled()
    expect(screen.queryByRole('button', { name: /Mejorar descripción con IA/ })).not.toBeInTheDocument()
  })

  it('invitado: sin imagen principal usa la de la galería, o vacío, y sin artista deja el nombre vacío', async () => {
    mockedGet.mockResolvedValue(
      makeArtwork({ main_image_url: '', artist_name: undefined, images: [{ id: 'a', image_url: 'https://img.test/a.jpg', order: 0 }] }),
    )
    renderPage()
    fireEvent.click(await screen.findByRole('button', { name: /Agregar al carrito/ }))
    expect(useCartStore.getState().items[0]).toMatchObject({ image: 'https://img.test/a.jpg', artist_name: '' })
  })

  it('invitado: sin ninguna imagen guarda la imagen vacía', async () => {
    mockedGet.mockResolvedValue(makeArtwork({ main_image_url: '', images: [] }))
    renderPage()
    fireEvent.click(await screen.findByRole('button', { name: /Agregar al carrito/ }))
    expect(useCartStore.getState().items[0].image).toBe('')
  })

  it('con sesión: agrega al carrito del servidor y avisa', async () => {
    useAuthStore.setState({ isAuthenticated: true })
    mockedAdd.mockResolvedValue({ detail: 'ok' })
    renderPage()
    fireEvent.click(await screen.findByRole('button', { name: /Agregar al carrito/ }))
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Obra agregada al carrito'))
    expect(mockedAdd).toHaveBeenCalledWith('art-1')
    expect(useCartStore.getState().items).toHaveLength(0)
  })

  it('con sesión: si el servidor falla muestra el mensaje de error', async () => {
    useAuthStore.setState({ isAuthenticated: true })
    mockedAdd.mockRejectedValue(new Error('Sin stock'))
    renderPage()
    fireEvent.click(await screen.findByRole('button', { name: /Agregar al carrito/ }))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith(expect.any(String)))
  })

  it('la dueña pide una sugerencia con IA y se le avisa que la revise', async () => {
    signInArtist('artist-1')
    mockedAi.mockResolvedValue({ ai_tags: {}, ai_description: 'x' })
    renderPage()
    fireEvent.click(await screen.findByRole('button', { name: /Mejorar descripción con IA/ }))
    await waitFor(() =>
      expect(toast.success).toHaveBeenCalledWith('Te sugerimos una descripción: revísala antes de usarla.'),
    )
    expect(mockedAi).toHaveBeenCalledWith('art-1')
  })

  it('si la IA devuelve la misma descripción de la dueña se lo dice', async () => {
    signInArtist('artist-1')
    const obra = makeArtwork()
    mockedGet.mockResolvedValue(obra)
    mockedAi.mockResolvedValue({ ai_tags: {}, ai_description: obra.description })
    renderPage()
    fireEvent.click(await screen.findByRole('button', { name: /Mejorar descripción con IA/ }))
    await waitFor(() =>
      expect(toast.success).toHaveBeenCalledWith('La IA no encontró una descripción distinta a la tuya.'),
    )
  })

  describe('la sugerida con IA (#S2)', () => {
    const conSugerida = () => makeArtwork({ description: 'Mi paisaje', ai_description: 'Un paisaje luminoso.' })

    it('la dueña la ve marcada aparte y su descripción sigue siendo la pública', async () => {
      signInArtist('artist-1')
      mockedGet.mockResolvedValue(conSugerida())
      renderPage()
      const caja = await screen.findByRole('region', { name: 'Descripción sugerida con IA' })
      expect(caja).toHaveTextContent('Sugerida con IA · solo tú la ves')
      expect(caja).toHaveTextContent('Un paisaje luminoso.')
      expect(screen.getByText('Mi paisaje')).toBeInTheDocument()
    })

    it('la usa o la descarta', async () => {
      signInArtist('artist-1')
      mockedGet.mockResolvedValue(conSugerida())
      mockedDecide.mockResolvedValue(conSugerida())
      renderPage()
      fireEvent.click(await screen.findByRole('button', { name: 'Usar esta descripción' }))
      await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Ahora es la descripción de tu obra.'))
      expect(mockedDecide).toHaveBeenLastCalledWith('art-1', true)
      fireEvent.click(screen.getByRole('button', { name: 'Descartar' }))
      await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Descartamos la sugerencia.'))
      expect(mockedDecide).toHaveBeenLastCalledWith('art-1', false)
    })

    it('si falla dice por qué', async () => {
      signInArtist('artist-1')
      mockedGet.mockResolvedValue(conSugerida())
      mockedDecide.mockRejectedValue(
        new AxiosError('x', 'ERR', undefined, undefined, {
          status: 400,
          data: { detail: 'Esta obra no tiene una descripción sugerida.' },
        } as AxiosResponse),
      )
      renderPage()
      fireEvent.click(await screen.findByRole('button', { name: 'Descartar' }))
      await waitFor(() => expect(toast.error).toHaveBeenCalledWith('Esta obra no tiene una descripción sugerida.'))
    })

    it('otra artista no la ve; si es igual a la descripción tampoco aparece', async () => {
      signInArtist('artist-2')
      mockedGet.mockResolvedValue(conSugerida())
      const otra = renderPage()
      await profileLoaded(otra.queryClient)
      expect(screen.queryByRole('region', { name: 'Descripción sugerida con IA' })).not.toBeInTheDocument()
      otra.unmount()

      signInArtist('artist-1')
      mockedGet.mockResolvedValue(makeArtwork({ description: 'Igual', ai_description: ' Igual ' }))
      const propia = renderPage()
      await profileLoaded(propia.queryClient)
      await screen.findByText('Igual')
      expect(screen.queryByRole('region', { name: 'Descripción sugerida con IA' })).not.toBeInTheDocument()
    })
  })

  it('dueña: si la IA no responde avisa que el servicio no está disponible', async () => {
    signInArtist('artist-1')
    mockedAi.mockRejectedValue(new Error('x'))
    renderPage()
    fireEvent.click(await screen.findByRole('button', { name: /Mejorar descripción con IA/ }))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('El servicio de IA no está disponible.'))
  })

  it('dueña: si usó la IA demasiadas veces seguidas (429) se lo dice', async () => {
    signInArtist('artist-1')
    mockedAi.mockRejectedValue(new AxiosError('x', 'ERR', undefined, undefined, { status: 429 } as AxiosResponse))
    renderPage()
    fireEvent.click(await screen.findByRole('button', { name: /Mejorar descripción con IA/ }))
    await waitFor(() =>
      expect(toast.error).toHaveBeenCalledWith('Usaste la IA muchas veces seguidas. Intenta en un minuto.'),
    )
  })

  it('el botón de IA no aparece para otra artista, ni para artistas sin perfil, ni para compradores', async () => {
    signInArtist('artist-2')
    const otra = renderPage()
    await screen.findByRole('button', { name: /Agregar al carrito/ })
    await profileLoaded(otra.queryClient)
    expect(screen.queryByRole('button', { name: /Mejorar descripción con IA/ })).not.toBeInTheDocument()
    otra.unmount()

    signInArtist(null)
    const sinPerfil = renderPage()
    await screen.findByRole('button', { name: /Agregar al carrito/ })
    await profileLoaded(sinPerfil.queryClient)
    expect(screen.queryByRole('button', { name: /Mejorar descripción con IA/ })).not.toBeInTheDocument()
    sinPerfil.unmount()

    mockedMyProfile.mockClear()
    useAuthStore.setState({ isAuthenticated: true, user: { id: 'u-2', role: 'buyer' } as never })
    renderPage()
    await screen.findByRole('button', { name: /Agregar al carrito/ })
    expect(screen.queryByRole('button', { name: /Mejorar descripción con IA/ })).not.toBeInTheDocument()
    expect(mockedMyProfile).not.toHaveBeenCalled()
  })

  it('la dueña no ve el botón de IA si la obra no está disponible', async () => {
    signInArtist('artist-1')
    mockedGet.mockResolvedValue(makeArtwork({ status: 'VENDIDA' }))
    const { queryClient } = renderPage()
    await screen.findByText('Volcán Galeras')
    await profileLoaded(queryClient)
    expect(screen.queryByRole('button', { name: /Mejorar descripción con IA/ })).not.toBeInTheDocument()
  })

  it('obra en subasta: ofrece ver subastas en lugar de comprar', async () => {
    mockedGet.mockResolvedValue(makeArtwork({ status: 'EN_SUBASTA' }))
    renderPage()
    fireEvent.click(await screen.findByRole('button', { name: /Ver subastas activas/ }))
    expect(screen.getByTestId('location')).toHaveTextContent('/auctions')
    expect(screen.queryByRole('button', { name: /Agregar al carrito/ })).not.toBeInTheDocument()
  })

  it('obra vendida: no ofrece comprar ni subastar', async () => {
    mockedGet.mockResolvedValue(makeArtwork({ status: 'VENDIDA' }))
    renderPage()
    await screen.findByText('Vendida')
    expect(screen.queryByRole('button', { name: /Agregar al carrito/ })).not.toBeInTheDocument()
    expect(screen.queryByRole('button', { name: /Ver subastas activas/ })).not.toBeInTheDocument()
  })

  it('muestra el artista de la obra con enlace a su perfil, sin pedir el perfil aparte', async () => {
    renderPage()
    const enlace = await screen.findByRole('link', { name: 'Ana Barniz' })
    expect(enlace).toHaveAttribute('href', '/artists/ana-barniz')
    expect(enlace.closest('p')).toHaveTextContent('de Ana Barniz')
    expect(mockedArtistBySlug).not.toHaveBeenCalled()
  })

  it('sin slug muestra el nombre sin enlace, y sin nombre no muestra la línea del artista', async () => {
    mockedGet.mockResolvedValue(makeArtwork({ artist_slug: undefined }))
    const { unmount } = renderPage()
    expect(await screen.findByText('Ana Barniz')).toBeInTheDocument()
    expect(screen.queryByRole('link', { name: 'Ana Barniz' })).not.toBeInTheDocument()
    unmount()
    mockedGet.mockResolvedValue(makeArtwork({ artist_name: undefined }))
    renderPage()
    expect(await screen.findByRole('heading', { name: 'Volcán Galeras' })).toBeInTheDocument()
    expect(screen.queryByText('Ana Barniz')).not.toBeInTheDocument()
  })

  it('muestra el botón Compartir con el nombre del artista en el texto', async () => {
    renderPage()
    fireEvent.click(await screen.findByRole('button', { name: 'Compartir' }))
    await waitFor(() =>
      expect(screen.getByRole('link', { name: 'WhatsApp' }).getAttribute('href')).toContain(
        encodeURIComponent('por Ana Barniz'),
      ),
    )
  })
})
