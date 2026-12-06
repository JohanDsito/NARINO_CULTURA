import { describe, expect, it, vi } from 'vitest'
import { QueryClient } from '@tanstack/react-query'

import { refrescarNombreDelCreador } from '@/utils/nombreDelCreador'

describe('refrescarNombreDelCreador', () => {
  it('vuelve a pedir el perfil del creador, sus obras y las del catálogo', async () => {
    const queryClient = new QueryClient()
    const invalidar = vi.spyOn(queryClient, 'invalidateQueries')

    await refrescarNombreDelCreador(queryClient)

    expect(invalidar.mock.calls.map(([filtro]) => filtro?.queryKey)).toEqual([
      ['artist-profile', 'me'],
      ['artist'],
      ['artists'],
      ['artworks'],
      ['artwork'],
      ['artist-artworks'],
    ])
  })
})
