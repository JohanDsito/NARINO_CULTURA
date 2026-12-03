import { QueryClient } from '@tanstack/react-query'
import { describe, expect, it, vi } from 'vitest'

import { conSeguimiento, refrescarSeguimientos } from './seguimientos'

describe('seguimientos (V-0032)', () => {
  it('conSeguimiento deja el estado del servidor y ajusta el contador sin bajar de 0', () => {
    expect(conSeguimiento({ followers_count: 4, is_following: false }, true)).toEqual({ followers_count: 5, is_following: true })
    expect(conSeguimiento({ followers_count: 4, is_following: true }, false)).toEqual({ followers_count: 3, is_following: false })
    expect(conSeguimiento({ followers_count: 4, is_following: true }, true)).toEqual({ followers_count: 4, is_following: true })
    expect(conSeguimiento({ followers_count: 0 }, false)).toEqual({ followers_count: 0, is_following: false })
    expect(conSeguimiento({ followers_count: 0, is_following: true }, false).followers_count).toBe(0)
  })

  it('refresca los dos tipos de perfil, los directorios y las listas de seguidores y seguidos', () => {
    const cliente = new QueryClient()
    const invalidar = vi.spyOn(cliente, 'invalidateQueries')
    refrescarSeguimientos(cliente)
    expect(invalidar.mock.calls.map(([filtro]) => filtro?.queryKey?.[0])).toEqual([
      'artist',
      'musician',
      'artists',
      'musicians',
      'artist-followers',
      'musician-followers',
      'artist-following',
      'musician-following',
    ])
  })
})
