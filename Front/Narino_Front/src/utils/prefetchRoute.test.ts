import { QueryClient } from '@tanstack/react-query'
import { beforeEach, describe, expect, it, vi } from 'vitest'

import { getArtworkById } from '@/api/artworks.api'
import { prefetchCurrentRoute } from './prefetchRoute'

vi.mock('@/api/artworks.api', () => ({ getArtworkById: vi.fn() }))

const mocked = vi.mocked(getArtworkById)
const ID = '9a99256b-3ac0-4b86-8a64-a864b5e68a3b'

describe('prefetchCurrentRoute', () => {
  beforeEach(() => mocked.mockReset())

  it('en el detalle de una obra la pide con la misma clave que la página', async () => {
    mocked.mockResolvedValue({ id: ID, title: 'Mar' } as never)
    const client = new QueryClient()
    prefetchCurrentRoute(client, `/artworks/${ID}/`)
    await vi.waitFor(() => expect(client.getQueryData(['artwork', ID])).toEqual({ id: ID, title: 'Mar' }))
    expect(mocked).toHaveBeenCalledWith(ID)
  })

  it('en otras páginas no pide nada', () => {
    const client = new QueryClient()
    for (const path of ['/', '/artworks', '/artworks/new', `/artworks/${ID}/edit`, '/auctions/1']) {
      prefetchCurrentRoute(client, path)
    }
    expect(mocked).not.toHaveBeenCalled()
  })
})
