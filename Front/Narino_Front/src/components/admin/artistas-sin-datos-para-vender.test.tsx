import { beforeEach, describe, expect, it, vi } from 'vitest'
import { screen, waitFor } from '@testing-library/react'

import { getSellersMissingData } from '@/api/shipping.api'
import { ArtistasSinDatosParaVender } from '@/components/admin/artistas-sin-datos-para-vender'
import { renderWithProviders } from '@/test/render'
import type { MissingSaleData } from '@/types'

vi.mock('@/api/shipping.api', () => ({ getSellersMissingData: vi.fn() }))

const mocked = vi.mocked(getSellersMissingData)
const artista = (id: string, for_sale_count: number, missing: string[]) => ({
  artist_id: id,
  slug: `artista-${id}`,
  artistic_name: `Artista ${id}`,
  email: `${id}@test.com`,
  for_sale_count,
  missing: missing as MissingSaleData[],
})

describe('ArtistasSinDatosParaVender', () => {
  beforeEach(() => vi.clearAllMocks())

  it('lista a quién le falta qué, con enlace a su perfil', async () => {
    mocked.mockResolvedValue([artista('a', 1, ['payout_account', 'shipping']), artista('b', 3, ['shipping', 'otro'])])
    renderWithProviders(<ArtistasSinDatosParaVender />)
    expect(await screen.findByRole('heading', { name: '2 artistas no pueden vender todavía' })).toBeInTheDocument()
    expect(screen.getByRole('link', { name: 'Artista a' })).toHaveAttribute('href', '/artists/artista-a')
    expect(screen.getByText('1 obra a la venta · le faltan datos de pago y envíos')).toBeInTheDocument()
    expect(screen.getByText('3 obras a la venta · le faltan envíos y otro')).toBeInTheDocument()
  })

  it('uno solo va en singular; sin ninguno no muestra nada', async () => {
    mocked.mockResolvedValueOnce([artista('a', 2, ['shipping'])])
    const { unmount } = renderWithProviders(<ArtistasSinDatosParaVender />)
    expect(await screen.findByRole('heading', { name: 'Un artista no puede vender todavía' })).toBeInTheDocument()
    unmount()
    mocked.mockResolvedValueOnce([])
    renderWithProviders(<ArtistasSinDatosParaVender />)
    await waitFor(() => expect(mocked).toHaveBeenCalledTimes(2))
    expect(screen.queryByRole('heading')).not.toBeInTheDocument()
    expect(screen.queryByText(/no pueden? vender/)).not.toBeInTheDocument()
  })
})
