import { describe, it, expect, vi, beforeEach } from 'vitest'
import { fireEvent, screen, waitFor } from '@testing-library/react'

import { getArtworkCategories, getArtworks } from '@/api/artworks.api'
import { getMusicalWorksCatalog } from '@/api/musicians.api'
import ArtworksCatalogPage from '@/pages/artworks/ArtworksCatalogPage'
import { useAuthStore } from '@/store/authStore'
import { makeArtwork, makeObraMusical, paginated } from '@/test/fixtures'
import { renderWithProviders } from '@/test/render'
import type { User } from '@/types'

vi.mock('@/api/artworks.api', () => ({ getArtworks: vi.fn(), getArtworkCategories: vi.fn() }))
vi.mock('@/api/musicians.api', () => ({ getMusicalWorksCatalog: vi.fn(), getMyMusicianProfile: vi.fn() }))
const mockedMusica = vi.mocked(getMusicalWorksCatalog)

const mockedArtworks = vi.mocked(getArtworks)
const mockedCategories = vi.mocked(getArtworkCategories)

describe('ArtworksCatalogPage', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    // mockReset también vacía las respuestas *Once que una prueba anterior no alcanzó a usar
    mockedArtworks.mockReset()
    mockedCategories.mockResolvedValue([{ id: 1, name: 'Pintura', slug: 'pintura' }])
  })

  it('lista obras con precio, categoría, etiqueta de estado y singular/plural del contador', async () => {
    mockedArtworks.mockResolvedValue(
      paginated([
        makeArtwork({ id: 'a1', title: 'Disponible' }),
        makeArtwork({ id: 'a2', title: 'En remate', status: 'EN_SUBASTA', category_detail: null }),
        makeArtwork({ id: 'a3', title: 'Ya vendida', status: 'VENDIDA', main_image_url: '', images: [{ id: 'i', image_url: 'https://img.test/x.jpg', order: 0 }] }),
        makeArtwork({ id: 'a4', title: 'Sin foto', main_image_url: '', images: [], artist_name: undefined }),
      ]),
    )
    renderWithProviders(<ArtworksCatalogPage />)
    expect(await screen.findByRole('link', { name: /Disponible/ })).toHaveAttribute('href', '/artworks/a1')
    expect(screen.getByText('4 obras encontradas')).toBeInTheDocument()
    expect(screen.getByText('En subasta')).toBeInTheDocument()
    expect(screen.getByText('Vendida')).toBeInTheDocument()
    expect(screen.getByRole('img', { name: 'Ya vendida' })).toHaveAttribute('src', 'https://img.test/x.jpg')
    expect(screen.getByRole('option', { name: 'Pintura' })).toBeInTheDocument()
    // Cada tarjeta dice de quién es la obra; sin nombre del artista, la línea no aparece
    expect(screen.getAllByText('de Ana Barniz')).toHaveLength(3)
  })

  it('usa el singular con una sola obra', async () => {
    mockedArtworks.mockResolvedValue(paginated([makeArtwork()]))
    renderWithProviders(<ArtworksCatalogPage />)
    expect(await screen.findByText('1 obra encontrada')).toBeInTheDocument()
  })

  it('muestra esqueletos al cargar y el vacío cuando no hay resultados', async () => {
    mockedArtworks.mockResolvedValue(paginated([], { count: 0 }))
    const { container } = renderWithProviders(<ArtworksCatalogPage />)
    expect(container.querySelectorAll('.animate-pulse')).toHaveLength(8)
    expect(await screen.findByText('No se encontraron obras con esos filtros.')).toBeInTheDocument()
    expect(screen.getByText('0 obras encontradas')).toBeInTheDocument()
    expect(screen.queryByText('← Anterior')).not.toBeInTheDocument()
  })

  it('filtra por búsqueda y categoría, y vuelve a la página 1', async () => {
    mockedArtworks.mockResolvedValue(paginated([makeArtwork()]))
    renderWithProviders(<ArtworksCatalogPage />)
    await screen.findByText('1 obra encontrada')

    fireEvent.change(screen.getByPlaceholderText('Buscar obras'), { target: { value: 'volcán' } })
    await waitFor(() =>
      expect(mockedArtworks).toHaveBeenLastCalledWith({ search: 'volcán', category: undefined, ordering: '-created_at', technique: undefined, price_min: undefined, price_max: undefined, page: 1, page_size: 12 }),
    )
    await screen.findByRole('option', { name: 'Pintura' })
    fireEvent.change(screen.getByLabelText('Filtrar por categoría'), { target: { value: '1' } })
    await waitFor(() =>
      expect(mockedArtworks).toHaveBeenLastCalledWith({ search: 'volcán', category: '1', ordering: '-created_at', technique: undefined, price_min: undefined, price_max: undefined, page: 1, page_size: 12 }),
    )
    // RF31: la categoría elegida se recuerda en el navegador para las recomendaciones
    expect(localStorage.getItem('nc_categorias_recientes')).toBe('[1]')
  })

  it('pagina hacia adelante y atrás respetando next y previous', async () => {
    mockedArtworks.mockResolvedValueOnce(paginated([makeArtwork({ title: 'Página uno' })], { next: 'n', count: 24 }))
    renderWithProviders(<ArtworksCatalogPage />)
    await screen.findByText('Página uno')
    expect(screen.getByRole('button', { name: '← Anterior' })).toBeDisabled()

    mockedArtworks.mockResolvedValueOnce(paginated([makeArtwork({ title: 'Página dos' })], { previous: 'p', count: 24 }))
    fireEvent.click(screen.getByRole('button', { name: 'Siguiente →' }))
    await screen.findByText('Página dos')
    expect(screen.getByText('Página 2')).toBeInTheDocument()
    expect(screen.getByRole('button', { name: 'Siguiente →' })).toBeDisabled()

    mockedArtworks.mockResolvedValueOnce(paginated([makeArtwork({ title: 'Página uno' })], { next: 'n', count: 24 }))
    fireEvent.click(screen.getByRole('button', { name: '← Anterior' }))
    await waitFor(() => expect(screen.getByText('Página 1')).toBeInTheDocument())
  })

  describe('filtros como en la app (orden, técnica y precio, en el servidor)', () => {
    beforeEach(() => mockedArtworks.mockResolvedValue(paginated([makeArtwork()])))

    const lastParams = () => mockedArtworks.mock.calls.at(-1)![0]

    it('ofrece los 4 órdenes y la lista de técnicas de la app, sin filtros activos al empezar', async () => {
      renderWithProviders(<ArtworksCatalogPage />)
      await screen.findByText('1 obra encontrada')
      const orden = screen.getByLabelText('Ordenar por')
      expect([...orden.querySelectorAll('option')].map((o) => o.textContent)).toEqual([
        'Más recientes',
        'Más vistas',
        'Menor precio',
        'Mayor precio',
      ])
      expect(screen.getByLabelText('Técnica')).toHaveValue('')
      expect(screen.getByRole('option', { name: 'Barniz de Pasto' })).toBeInTheDocument()
      expect(screen.queryByText('Limpiar filtros')).not.toBeInTheDocument()
    })

    it('orden, técnica y precio viajan al servidor y vuelven a la página 1', async () => {
      mockedArtworks.mockResolvedValueOnce(paginated([makeArtwork({ title: 'Página uno' })], { next: 'n', count: 24 }))
      renderWithProviders(<ArtworksCatalogPage />)
      await screen.findByText('Página uno')
      fireEvent.click(screen.getByRole('button', { name: 'Siguiente →' }))
      await waitFor(() => expect(lastParams()).toMatchObject({ page: 2 }))

      fireEvent.change(screen.getByLabelText('Ordenar por'), { target: { value: 'price' } })
      await waitFor(() => expect(lastParams()).toMatchObject({ ordering: 'price', page: 1 }))
      fireEvent.change(screen.getByLabelText('Técnica'), { target: { value: 'Barniz de Pasto' } })
      await waitFor(() => expect(lastParams()).toMatchObject({ technique: 'Barniz de Pasto' }))
      fireEvent.change(screen.getByLabelText('Precio mínimo'), { target: { value: '100000' } })
      fireEvent.change(screen.getByLabelText('Precio máximo'), { target: { value: '500000' } })
      await waitFor(() =>
        expect(lastParams()).toEqual({
          search: undefined,
          category: undefined,
          ordering: 'price',
          technique: 'Barniz de Pasto',
          price_min: 100000,
          price_max: 500000,
          page: 1,
          page_size: 12,
        }),
      )
    })

    it('un mínimo mayor que el máximo avisa y no cambia la búsqueda hasta corregirlo', async () => {
      renderWithProviders(<ArtworksCatalogPage />)
      await screen.findByText('1 obra encontrada')
      fireEvent.change(screen.getByLabelText('Precio máximo'), { target: { value: '200000' } })
      await waitFor(() => expect(lastParams()).toMatchObject({ price_max: 200000 }))
      const calls = mockedArtworks.mock.calls.length
      fireEvent.change(screen.getByLabelText('Precio mínimo'), { target: { value: '300000' } })
      expect(screen.getByRole('alert')).toHaveTextContent('El mínimo no puede ser mayor que el máximo')
      expect(mockedArtworks.mock.calls.length).toBe(calls)
      fireEvent.change(screen.getByLabelText('Precio mínimo'), { target: { value: '150000' } })
      expect(screen.queryByRole('alert')).not.toBeInTheDocument()
      await waitFor(() => expect(lastParams()).toMatchObject({ price_min: 150000, price_max: 200000 }))
    })

    it('un precio negativo avisa y no se manda', async () => {
      renderWithProviders(<ArtworksCatalogPage />)
      await screen.findByText('1 obra encontrada')
      fireEvent.change(screen.getByLabelText('Precio mínimo'), { target: { value: '-5' } })
      expect(screen.getByRole('alert')).toHaveTextContent('El precio no puede ser negativo.')
      fireEvent.change(screen.getByLabelText('Precio mínimo'), { target: { value: '' } })
      fireEvent.change(screen.getByLabelText('Precio máximo'), { target: { value: '-1' } })
      expect(screen.getByRole('alert')).toHaveTextContent('El precio no puede ser negativo.')
      expect(lastParams()).toMatchObject({ price_min: undefined, price_max: undefined })
    })

    it('"Limpiar filtros" vuelve a todo por defecto', async () => {
      renderWithProviders(<ArtworksCatalogPage />)
      await screen.findByText('1 obra encontrada')
      fireEvent.change(screen.getByLabelText('Ordenar por'), { target: { value: '-views_count' } })
      await waitFor(() => expect(lastParams()).toMatchObject({ ordering: '-views_count' }))
      fireEvent.change(screen.getByLabelText('Técnica'), { target: { value: 'Tamo' } })
      fireEvent.click(screen.getByText('Limpiar filtros'))
      expect(screen.getByLabelText('Ordenar por')).toHaveValue('-created_at')
      expect(screen.getByLabelText('Técnica')).toHaveValue('')
      expect(screen.queryByText('Limpiar filtros')).not.toBeInTheDocument()
      // Vuelve a la búsqueda inicial (la que ya estaba en caché)
      expect(await screen.findByText('1 obra encontrada')).toBeInTheDocument()
    })

    it.each([
      ['la técnica', 'Técnica', 'Tamo'],
      ['el mínimo', 'Precio mínimo', '1000'],
      ['el máximo', 'Precio máximo', '9000'],
    ])('con %s activo se puede limpiar', async (_caso, label, value) => {
      renderWithProviders(<ArtworksCatalogPage />)
      await screen.findByText('1 obra encontrada')
      fireEvent.change(screen.getByLabelText(label), { target: { value } })
      expect(screen.getByText('Limpiar filtros')).toBeInTheDocument()
    })
  })

  describe('pestañas de arte y de música', () => {
    beforeEach(() => {
      mockedArtworks.mockResolvedValue(paginated([makeArtwork({ id: 'a1', title: 'Barniz' })]))
      mockedMusica.mockResolvedValue(paginated([makeObraMusical({ title: 'Guaneña' })]))
      useAuthStore.setState({ user: null, isAuthenticated: false })
    })

    it('abre en obras de arte y pasa a obras musicales y de vuelta, con la pestaña en la dirección', async () => {
      renderWithProviders(<ArtworksCatalogPage />)
      expect(screen.getByRole('tab', { name: 'Obras de arte' })).toHaveAttribute('aria-selected', 'true')
      expect(await screen.findByRole('link', { name: /Barniz/ })).toBeInTheDocument()
      expect(screen.getByText('Artes plásticas')).toBeInTheDocument()
      expect(mockedMusica).not.toHaveBeenCalled()

      fireEvent.click(screen.getByRole('tab', { name: 'Obras musicales' }))
      expect(screen.getByTestId('location')).toHaveTextContent('/?tipo=musica')
      expect(screen.getByRole('tab', { name: 'Obras musicales' })).toHaveAttribute('aria-selected', 'true')
      expect(screen.getByRole('tabpanel', { name: 'Obras musicales' })).toBeInTheDocument()
      expect(await screen.findByRole('heading', { name: 'Guaneña' })).toBeInTheDocument()
      expect(screen.getByText('Música')).toBeInTheDocument()
      expect(screen.getByText(/de músicos nariñenses, de la más reciente a la más antigua/)).toBeInTheDocument()

      fireEvent.click(screen.getByRole('tab', { name: 'Obras de arte' }))
      expect(screen.getByTestId('location')).toHaveTextContent(/^\/$/)
      expect(screen.getByRole('tabpanel', { name: 'Obras de arte' })).toBeInTheDocument()
    })

    it('un enlace con ?tipo=musica abre directo en la música', async () => {
      renderWithProviders(<ArtworksCatalogPage />, { route: '/artworks?tipo=musica' })
      expect(await screen.findByRole('heading', { name: 'Guaneña' })).toBeInTheDocument()
      expect(mockedArtworks).not.toHaveBeenCalled()
    })

    it('«Añadir obra» lo ve el artista; el comprador y quien no inició sesión no', async () => {
      const { unmount } = renderWithProviders(<ArtworksCatalogPage />)
      await screen.findByRole('link', { name: /Barniz/ })
      expect(screen.queryByRole('button', { name: /Añadir obra/ })).not.toBeInTheDocument()
      unmount()

      useAuthStore.setState({ user: { id: 'c', role: 'buyer' } as User, isAuthenticated: true })
      const comprador = renderWithProviders(<ArtworksCatalogPage />)
      await screen.findByRole('link', { name: /Barniz/ })
      expect(screen.queryByRole('button', { name: /Añadir obra/ })).not.toBeInTheDocument()
      comprador.unmount()

      useAuthStore.setState({ user: { id: 'a', role: 'artist' } as User, isAuthenticated: true })
      renderWithProviders(<ArtworksCatalogPage />)
      expect(screen.getByRole('button', { name: /Añadir obra/ })).toBeInTheDocument()
    })
  })
})
