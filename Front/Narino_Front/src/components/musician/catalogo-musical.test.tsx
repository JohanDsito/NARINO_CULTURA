import { describe, it, expect, vi, beforeEach } from 'vitest'
import { fireEvent, screen, waitFor } from '@testing-library/react'

import { getMusicalWorksCatalog } from '@/api/musicians.api'
import { CatalogoMusical } from '@/components/musician/catalogo-musical'
import { makeObraMusical, paginated } from '@/test/fixtures'
import { renderWithProviders } from '@/test/render'

vi.mock('@/api/musicians.api', () => ({ getMusicalWorksCatalog: vi.fn() }))
const mockedCatalog = vi.mocked(getMusicalWorksCatalog)

describe('CatalogoMusical', () => {
  beforeEach(() => {
    mockedCatalog.mockReset()
  })

  it('carga y lista las obras en el orden en que llegan del servidor, con el contador', async () => {
    mockedCatalog.mockResolvedValue(
      paginated([makeObraMusical({ id: 'm2', title: 'Bambuco nuevo' }), makeObraMusical({ id: 'm1', title: 'Sanjuanito' })]),
    )
    const { container } = renderWithProviders(<CatalogoMusical />)
    expect(container.querySelectorAll('.animate-pulse')).toHaveLength(6)
    const titulos = await screen.findAllByRole('heading', { level: 3 })
    expect(titulos.map((t) => t.textContent)).toEqual(['Bambuco nuevo', 'Sanjuanito'])
    expect(screen.getByText('2 obras musicales, de la más reciente a la más antigua')).toBeInTheDocument()
    expect(mockedCatalog).toHaveBeenCalledWith({ search: undefined, page: 1, page_size: 12 })
  })

  it('una sola obra se cuenta en singular', async () => {
    mockedCatalog.mockResolvedValue(paginated([makeObraMusical()]))
    renderWithProviders(<CatalogoMusical />)
    expect(await screen.findByText('1 obra musical, de la más reciente a la más antigua')).toBeInTheDocument()
  })

  it('sin obras lo dice; con una búsqueda sin resultados, lo dice distinto', async () => {
    mockedCatalog.mockResolvedValue(paginated([]))
    renderWithProviders(<CatalogoMusical />)
    expect(await screen.findByText('Todavía no hay obras musicales.')).toBeInTheDocument()
    fireEvent.change(screen.getByLabelText('Buscar obras musicales'), { target: { value: 'zzz' } })
    expect(await screen.findByText('No hay obras musicales con esa búsqueda.')).toBeInTheDocument()
    expect(mockedCatalog).toHaveBeenLastCalledWith({ search: 'zzz', page: 1, page_size: 12 })
  })

  it('pasa de página y una búsqueda nueva vuelve a la primera', async () => {
    mockedCatalog.mockResolvedValue(paginated([makeObraMusical()], { next: 'p2', count: 13 }))
    renderWithProviders(<CatalogoMusical />)
    fireEvent.click(await screen.findByRole('button', { name: /Siguiente/ }))
    await waitFor(() => expect(mockedCatalog).toHaveBeenLastCalledWith({ search: undefined, page: 2, page_size: 12 }))
    fireEvent.change(screen.getByLabelText('Buscar obras musicales'), { target: { value: 'guan' } })
    await waitFor(() => expect(mockedCatalog).toHaveBeenLastCalledWith({ search: 'guan', page: 1, page_size: 12 }))
  })
})
