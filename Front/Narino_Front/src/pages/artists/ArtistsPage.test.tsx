import { describe, it, expect, beforeEach, vi } from 'vitest'
import { QueryClient, QueryClientProvider } from '@tanstack/react-query'
import { fireEvent, render, screen, waitFor } from '@testing-library/react'
import { MemoryRouter } from 'react-router-dom'

import { getArtistFilterOptions, listArtistProfiles } from '@/api/artists.api'
import { listMusicians } from '@/api/musicians.api'
import ArtistsPage from '@/pages/artists/ArtistsPage'
import { LocationProbe } from '@/test/location-probe'
import type { ArtistProfile } from '@/types'

vi.mock('@/api/artists.api', () => ({ listArtistProfiles: vi.fn(), getArtistFilterOptions: vi.fn() }))
vi.mock('@/api/musicians.api', () => ({ listMusicians: vi.fn() }))

const mockedList = vi.mocked(listArtistProfiles)
const mockedOpciones = vi.mocked(getArtistFilterOptions)
const mockedMusicians = vi.mocked(listMusicians)

function artist(overrides: Partial<ArtistProfile>): ArtistProfile {
  return {
    id: overrides.slug ?? 'id',
    user_id: `user-${overrides.slug ?? 'id'}`,
    slug: 'slug',
    artistic_name: 'Artista',
    discipline: 'Pintor',
    city: 'Pasto',
    followers_count: 0,
    is_public: true,
    ...overrides,
  } as ArtistProfile
}

const ANA = artist({ slug: 'ana', artistic_name: 'Ana Barniz' })
const LUIS = artist({ slug: 'luis', artistic_name: 'Taller del Volcán', discipline: 'Escultor' })
const MUSICO = artist({ slug: 'rondador', artistic_name: 'Rondador', user_id: 'user-musico' })

function renderPage(ruta = '/artists') {
  const queryClient = new QueryClient({ defaultOptions: { queries: { retry: false } } })
  return render(
    <QueryClientProvider client={queryClient}>
      <MemoryRouter initialEntries={[ruta]}>
        <LocationProbe />
        <ArtistsPage />
      </MemoryRouter>
    </QueryClientProvider>,
  )
}

describe('ArtistsPage', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    mockedOpciones.mockResolvedValue({ disciplines: ['Escultura', 'Pintura'], cities: ['Ipiales', 'Pasto'], services: ['Murales'] })
    mockedMusicians.mockResolvedValue({ results: [{ user_id: 'user-musico' }] } as never)
    mockedList.mockImplementation(async (params) =>
      params?.search ? [LUIS] : [ANA, LUIS, MUSICO],
    )
  })

  it('lista los artistas visuales y deja fuera a los músicos', async () => {
    renderPage()
    expect(await screen.findByText('Ana Barniz')).toBeInTheDocument()
    expect(screen.getByText('Taller del Volcán')).toBeInTheDocument()
    await waitFor(() => expect(screen.queryByText('Rondador')).not.toBeInTheDocument())
    expect(mockedList).toHaveBeenCalledWith({ search: undefined, page_size: 100 })
  })

  it('un artista respaldado lleva la insignia de Corpocarnaval en lugar de «Público» (RF43)', async () => {
    mockedList.mockResolvedValue([artist({ slug: 'ana', artistic_name: 'Ana Barniz', is_endorsed: true }), LUIS])
    renderPage()
    expect(await screen.findByText('Respaldo de Corpocarnaval')).toBeInTheDocument()
    expect(screen.getAllByText('Público')).toHaveLength(1)
    expect(screen.getByRole('searchbox', { name: 'Buscar artistas' })).toHaveAttribute(
      'placeholder',
      'Buscar artistas',
    )
  })

  it('V-0034: la tarjeta lleva al perfil; con foto, la foto se abre en grande', async () => {
    mockedList.mockResolvedValue([artist({ slug: 'ana', artistic_name: 'Ana Barniz', profile_image_url: 'https://cdn.example.com/ana.jpg' }), LUIS])
    renderPage()
    expect(await screen.findByRole('link', { name: 'Ana Barniz' })).toHaveAttribute('href', '/artists/ana')
    fireEvent.click(screen.getByRole('button', { name: 'Ver foto de perfil de Ana Barniz' }))
    expect(screen.getByRole('dialog', { name: 'Foto de perfil de Ana Barniz' })).toBeInTheDocument()
    // Sin foto, la inicial y ningún botón
    expect(screen.queryByRole('button', { name: /Ver foto de perfil de Luis/ })).not.toBeInTheDocument()
  })

  it('busca en el servidor cuando la persona deja de escribir', async () => {
    renderPage()
    await screen.findByText('Ana Barniz')

    const input = screen.getByRole('searchbox', { name: 'Buscar artistas' })
    fireEvent.change(input, { target: { value: 'v' } })
    fireEvent.change(input, { target: { value: 'vol' } })
    fireEvent.change(input, { target: { value: ' volcán ' } })

    await waitFor(() =>
      expect(mockedList).toHaveBeenLastCalledWith({ search: 'volcán', page_size: 100 }),
    )
    await waitFor(() => expect(screen.queryByText('Ana Barniz')).not.toBeInTheDocument())
    expect(screen.getByText('Taller del Volcán')).toBeInTheDocument()
    // Una petición inicial y una sola para la búsqueda: no una por cada tecla
    expect(mockedList).toHaveBeenCalledTimes(2)
  })

  it('avisa cuando la búsqueda no encuentra a nadie', async () => {
    mockedList.mockImplementation(async (params) => (params?.search ? [] : [ANA]))
    renderPage()
    await screen.findByText('Ana Barniz')
    fireEvent.change(screen.getByRole('searchbox', { name: 'Buscar artistas' }), {
      target: { value: 'zzz' },
    })
    expect(await screen.findByText('Sin resultados para tu búsqueda.')).toBeInTheDocument()
  })

  it('V-0034: los filtros de la URL llegan al servidor y se muestran elegidos', async () => {
    renderPage('/artists?disciplina=Pintura&ciudad=Pasto&oficio=Murales&respaldo=si&orden=-followers_count')
    await screen.findByText('Ana Barniz')
    expect(mockedList).toHaveBeenLastCalledWith({
      search: undefined,
      page_size: 100,
      discipline: 'Pintura',
      city: 'Pasto',
      service: 'Murales',
      endorsed: true,
      ordering: '-followers_count',
    })
    expect(await screen.findByRole('option', { name: 'Escultura' })).toBeInTheDocument()
    expect(screen.getByLabelText('Disciplina')).toHaveValue('Pintura')
    expect(screen.getByLabelText('Ciudad')).toHaveValue('Pasto')
    expect(screen.getByLabelText('Oficio')).toHaveValue('Murales')
    expect(screen.getByLabelText('Ordenar por')).toHaveValue('-followers_count')
    expect(screen.getByRole('checkbox', { name: 'Con respaldo de Corpocarnaval' })).toBeChecked()
    // Dos artistas visuales: el músico se queda por fuera también del conteo
    expect(screen.getByText('2 artistas')).toBeInTheDocument()
  })

  it('V-0034: elegir un filtro lo pone en la URL y «Limpiar filtros» los quita todos', async () => {
    renderPage('/artists?pagina=2')
    await screen.findByText('Ana Barniz')
    expect(screen.queryByRole('button', { name: 'Limpiar filtros' })).not.toBeInTheDocument()

    fireEvent.change(await screen.findByLabelText('Ciudad'), { target: { value: 'Ipiales' } })
    fireEvent.click(screen.getByRole('checkbox', { name: 'Con respaldo de Corpocarnaval' }))
    await waitFor(() =>
      expect(screen.getByTestId('location')).toHaveTextContent('/artists?pagina=2&ciudad=Ipiales&respaldo=si'),
    )
    await waitFor(() =>
      expect(mockedList).toHaveBeenLastCalledWith(expect.objectContaining({ city: 'Ipiales', endorsed: true })),
    )

    // Desmarcar el respaldo lo quita de la URL; una opción vacía, también
    fireEvent.click(screen.getByRole('checkbox', { name: 'Con respaldo de Corpocarnaval' }))
    fireEvent.change(screen.getByLabelText('Ordenar por'), { target: { value: 'artistic_name' } })
    await waitFor(() =>
      expect(screen.getByTestId('location')).toHaveTextContent('/artists?pagina=2&ciudad=Ipiales&orden=artistic_name'),
    )
    fireEvent.change(screen.getByLabelText('Ciudad'), { target: { value: '' } })
    await waitFor(() => expect(screen.getByTestId('location')).toHaveTextContent('/artists?pagina=2&orden=artistic_name'))

    fireEvent.click(screen.getByRole('button', { name: 'Limpiar filtros' }))
    // Lo que no es un filtro del directorio se queda
    await waitFor(() => expect(screen.getByTestId('location')).toHaveTextContent(/^\/artists\?pagina=2$/))
    expect(screen.queryByRole('button', { name: 'Limpiar filtros' })).not.toBeInTheDocument()
  })

  it('V-0034: con filtros y sin nadie lo dice; un solo artista se cuenta en singular', async () => {
    mockedList.mockImplementation(async (params) => (params?.city ? [] : [ANA]))
    renderPage('/artists?orden=artistic_name')
    expect(await screen.findByText('1 artista')).toBeInTheDocument()
    fireEvent.change(await screen.findByLabelText('Ciudad'), { target: { value: 'Pasto' } })
    expect(await screen.findByText('Ningún artista coincide con los filtros.')).toBeInTheDocument()
    expect(screen.getByText('0 artistas')).toBeInTheDocument()
  })
})

describe('ArtistsPage: sin artistas', () => {
  it('sin búsqueda ni artistas muestra "No hay artistas disponibles."', async () => {
    vi.clearAllMocks()
    mockedOpciones.mockResolvedValue({ disciplines: [], cities: [], services: [] })
    mockedMusicians.mockResolvedValue({ results: [] } as never)
    mockedList.mockResolvedValue([])
    renderPage()
    expect(await screen.findByText('No hay artistas disponibles.')).toBeInTheDocument()
    expect(screen.queryByText('Sin resultados para tu búsqueda.')).not.toBeInTheDocument()
  })
})