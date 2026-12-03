import { describe, it, expect, vi, beforeEach } from 'vitest'
import { fireEvent, screen, waitFor } from '@testing-library/react'

import { getMusicGenres, getMusicianFilterOptions, listMusicians, musicDiscovery } from '@/api/musicians.api'
import MusicDiscoveryPage from '@/pages/musicians/MusicDiscoveryPage'
import MusicianDirectoryPage from '@/pages/musicians/MusicianDirectoryPage'
import { paginated } from '@/test/fixtures'
import { renderWithProviders } from '@/test/render'
import { usePilotStore } from '@/store/pilotStore'
import type { MusicianProfile } from '@/types'

vi.mock('@/api/musicians.api', () => ({
  listMusicians: vi.fn(),
  musicDiscovery: vi.fn(),
  getMusicGenres: vi.fn(),
  getMusicianFilterOptions: vi.fn(),
}))

const mockedList = vi.mocked(listMusicians)
const mockedDiscovery = vi.mocked(musicDiscovery)
const mockedGeneros = vi.mocked(getMusicGenres)
const mockedOpciones = vi.mocked(getMusicianFilterOptions)

function musician(id: string, overrides: Partial<MusicianProfile> = {}): MusicianProfile {
  return {
    id,
    slug: `musico-${id}`,
    artistic_name: `Músico ${id}`,
    aggregation_type: 'BANDA',
    city: 'Pasto',
    genres: [
      { id: 1, name: 'Rock', slug: 'rock', description: '', icon: '' },
      { id: 2, name: 'Folk', slug: 'folk', description: '', icon: '' },
      { id: 3, name: 'Jazz', slug: 'jazz', description: '', icon: '' },
      { id: 4, name: 'Pop', slug: 'pop', description: '', icon: '' },
    ],
    spotify_url: 'https://open.spotify.com/x',
    // V-0035: YouTube sale del contacto que la persona publicó
    contact: { website_url: '', instagram_url: '', facebook_url: '', tiktok_url: '', youtube_url: 'https://youtube.com/x', phone: '' },
    profile_image_url: 'https://img.test/m.jpg',
    is_verified: true,
    ...overrides,
  } as MusicianProfile
}

describe('MusicianDirectoryPage', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    mockedGeneros.mockResolvedValue([
      { id: 6, name: 'Bambuco', slug: 'bambuco', description: '', icon: '' },
      { id: 5, name: 'Música andina', slug: 'andina', description: '', icon: '' },
    ])
    mockedOpciones.mockResolvedValue({ cities: ['Ipiales', 'Pasto'] })
  })

  it('lista músicos con tipo, verificado, ciudad, tres géneros y redes', async () => {
    mockedList.mockResolvedValue(paginated([musician('1')]))
    const { container } = renderWithProviders(<MusicianDirectoryPage />)
    expect(container.querySelectorAll('.animate-pulse')).toHaveLength(9)
    // Se espera con una consulta de texto (barata): findByRole recorre el árbol de accesibilidad y con carga se pasa del 1 s
    expect((await screen.findByText('Músico 1')).closest('a')).toHaveAttribute('href', '/musicians/musico-1')
    expect(screen.getByText('Banda')).toBeInTheDocument()
    expect(screen.getByText('Verificado')).toBeInTheDocument()
    expect(screen.getByText('📍 Pasto')).toBeInTheDocument()
    expect(screen.getByText('Rock')).toBeInTheDocument()
    expect(screen.queryByText('Pop')).not.toBeInTheDocument()
    expect(container.querySelector('img')).toHaveAttribute('src', 'https://img.test/m.jpg')
    expect(mockedList).toHaveBeenCalledWith({ search: undefined, aggregation_type: undefined, page_size: 18 })
  })

  it('músico mínimo: inicial como avatar, tipo desconocido tal cual y sin extras', async () => {
    mockedList.mockResolvedValue(
      paginated([
        musician('2', { profile_image_url: '', is_verified: false, city: '', genres: [], spotify_url: '', contact: null, aggregation_type: 'OTRO' as MusicianProfile['aggregation_type'] }),
      ]),
    )
    renderWithProviders(<MusicianDirectoryPage />)
    expect(await screen.findByText('M', { selector: 'span' })).toBeInTheDocument()
    expect(screen.getByText('OTRO')).toBeInTheDocument()
    expect(screen.queryByText('Verificado')).not.toBeInTheDocument()
    expect(screen.queryByText(/📍/)).not.toBeInTheDocument()
  })

  it('busca por texto y filtra por tipo de agrupación desde la URL', async () => {
    mockedList.mockResolvedValue(paginated([musician('1')]))
    renderWithProviders(<MusicianDirectoryPage />, { route: '/musicians' })
    await screen.findByText('Músico 1')
    fireEvent.change(screen.getByRole('searchbox', { name: 'Buscar músicos' }), { target: { value: 'andino' } })
    await waitFor(() => expect(mockedList).toHaveBeenLastCalledWith({ search: 'andino', aggregation_type: undefined, page_size: 18 }))
    fireEvent.change(screen.getByLabelText('Tipo de agrupación'), { target: { value: 'DUO' } })
    await waitFor(() => expect(mockedList).toHaveBeenLastCalledWith({ search: 'andino', aggregation_type: 'DUO', page_size: 18 }))
    expect(screen.getByTestId('location')).toHaveTextContent('/musicians?tipo=DUO')
    expect(screen.getByRole('link', { name: 'Probar →' })).toHaveAttribute('href', '/music-discovery')
  })

  it('V-0034: los filtros de la URL llegan al servidor, se ven elegidos y se limpian', async () => {
    mockedList.mockResolvedValue(paginated([musician('1'), musician('2')], { count: 2 }))
    renderWithProviders(<MusicianDirectoryPage />, {
      route: '/musicians?genero=andina&ciudad=Pasto&tipo=BANDA&verificado=si&orden=-followers_count',
    })
    await screen.findByText('Músico 1')
    expect(mockedList).toHaveBeenLastCalledWith({
      search: undefined,
      genre: 'andina',
      city: 'Pasto',
      aggregation_type: 'BANDA',
      is_verified: true,
      ordering: '-followers_count',
      page_size: 18,
    })
    expect(await screen.findByRole('option', { name: 'Música andina' })).toBeInTheDocument()
    expect(await screen.findByRole('option', { name: 'Ipiales' })).toBeInTheDocument()
    expect(screen.getByLabelText('Género')).toHaveValue('andina')
    expect(screen.getByLabelText('Ciudad')).toHaveValue('Pasto')
    expect(screen.getByLabelText('Ordenar por')).toHaveValue('-followers_count')
    expect(screen.getByRole('checkbox', { name: 'Solo verificados' })).toBeChecked()
    expect(screen.getByText('2 músicos')).toBeInTheDocument()

    fireEvent.click(screen.getByRole('button', { name: 'Limpiar filtros' }))
    await waitFor(() => expect(screen.getByTestId('location')).toHaveTextContent(/^\/musicians$/))
    expect(screen.getByRole('checkbox', { name: 'Solo verificados' })).not.toBeChecked()
  })

  it('V-0034: un solo músico se cuenta en singular; sin datos, cero', async () => {
    mockedList.mockResolvedValueOnce(paginated([musician('1')]))
    mockedList.mockResolvedValueOnce(undefined as never)
    renderWithProviders(<MusicianDirectoryPage />, { route: '/musicians' })
    expect(await screen.findByText('1 músico')).toBeInTheDocument()
    fireEvent.click(screen.getByRole('checkbox', { name: 'Solo verificados' }))
    expect(await screen.findByText('0 músicos')).toBeInTheDocument()
  })

  it('sin resultados muestra el vacío', async () => {
    mockedList.mockResolvedValue(paginated([]))
    renderWithProviders(<MusicianDirectoryPage />)
    expect(await screen.findByText('No se encontraron músicos con esos criterios.')).toBeInTheDocument()
  })
})

describe('MusicDiscoveryPage', () => {
  beforeEach(() => usePilotStore.setState({ busquedas: 0 }))
  beforeEach(() => vi.clearAllMocks())

  const RESULT = {
    query: 'rock en pasto',
    filters_applied: { city: 'Pasto', genre: '', region: 'Nariño' },
    count: 2,
    results: [musician('1'), musician('2', { profile_image_url: '', city: '', genres: [], aggregation_type: 'OTRO' as MusicianProfile['aggregation_type'] })],
  }

  it('estado inicial: invitación a escribir y botón deshabilitado', () => {
    renderWithProviders(<MusicDiscoveryPage />)
    expect(screen.getByText('Escribe tu búsqueda arriba para descubrir músicos con IA')).toBeInTheDocument()
    expect(screen.getByRole('button', { name: /Buscar/ })).toBeDisabled()
  })

  it('busca con el botón: muestra "Analizando…", filtros detectados y resultados', async () => {
    let resolve!: (v: typeof RESULT) => void
    mockedDiscovery.mockReturnValueOnce(new Promise((r) => { resolve = r }) as never)
    renderWithProviders(<MusicDiscoveryPage />)
    fireEvent.change(screen.getByPlaceholderText(/Banda de cumbia/), { target: { value: 'rock en pasto' } })
    fireEvent.click(screen.getByRole('button', { name: /Buscar/ }))
    expect(await screen.findByText('Analizando tu búsqueda con IA…')).toBeInTheDocument()
    expect(screen.getByRole('button', { name: /Buscando…/ })).toBeDisabled()
    resolve(RESULT)
    expect(await screen.findByText('2 músicos encontrados para "rock en pasto"')).toBeInTheDocument()
    expect(mockedDiscovery.mock.calls[0][0]).toBe('rock en pasto')
    expect(screen.getByText('city: Pasto')).toBeInTheDocument()
    expect(screen.getByText('region: Nariño')).toBeInTheDocument()
    expect(screen.queryByText(/genre:/)).not.toBeInTheDocument()
    expect(screen.getByRole('link', { name: /Músico 1/ })).toHaveAttribute('href', '/musicians/musico-1')
    expect(screen.getByText('OTRO')).toBeInTheDocument()
    // Prueba piloto guiada: una búsqueda con resultados avisa a la franja (cuenta para la T4 si está en curso)
    expect(usePilotStore.getState().busquedas).toBe(1)
  })

  it('la tecla Enter también busca; otras teclas no; una búsqueda en blanco se ignora', async () => {
    mockedDiscovery.mockResolvedValue({ ...RESULT, count: 1, results: [musician('1')], filters_applied: {} })
    renderWithProviders(<MusicDiscoveryPage />)
    const input = screen.getByPlaceholderText(/Banda de cumbia/)
    fireEvent.keyDown(input, { key: 'Enter' })
    expect(mockedDiscovery).not.toHaveBeenCalled()
    fireEvent.change(input, { target: { value: 'jazz' } })
    fireEvent.keyDown(input, { key: 'a' })
    expect(mockedDiscovery).not.toHaveBeenCalled()
    fireEvent.keyDown(input, { key: 'Enter' })
    expect(await screen.findByText(/1 músico encontrado para/)).toBeInTheDocument()
    expect(screen.queryByText('Filtros detectados:')).not.toBeInTheDocument()
  })

  it('sin coincidencias lo indica; respuesta sin filtros declarados tampoco falla', async () => {
    mockedDiscovery.mockResolvedValue({ query: 'x', filters_applied: undefined as never, count: 0, results: [] })
    renderWithProviders(<MusicDiscoveryPage />)
    fireEvent.change(screen.getByPlaceholderText(/Banda de cumbia/), { target: { value: 'x' } })
    fireEvent.click(screen.getByRole('button', { name: /Buscar/ }))
    expect(await screen.findByText('No se encontraron músicos para esa búsqueda.')).toBeInTheDocument()
    // Sin resultados no cuenta para la T4
    expect(usePilotStore.getState().busquedas).toBe(0)
  })

  it('al elegir un ejemplo rellena el campo y busca', async () => {
    mockedDiscovery.mockResolvedValue({ ...RESULT, filters_applied: {} })
    renderWithProviders(<MusicDiscoveryPage />)
    fireEvent.click(screen.getByRole('button', { name: 'Colectivo de jazz contemporáneo' }))
    expect(screen.getByPlaceholderText(/Banda de cumbia/)).toHaveValue('Colectivo de jazz contemporáneo')
    await waitFor(() => expect(mockedDiscovery).toHaveBeenCalled())
  })

  it('al elegir un ejemplo busca con el texto del ejemplo, no con el anterior', async () => {
    mockedDiscovery.mockResolvedValue({ ...RESULT, filters_applied: {} })
    renderWithProviders(<MusicDiscoveryPage />)
    fireEvent.click(screen.getByRole('button', { name: 'Colectivo de jazz contemporáneo' }))
    await waitFor(() => expect(mockedDiscovery.mock.calls[0][0]).toBe('Colectivo de jazz contemporáneo'))
  })
})
