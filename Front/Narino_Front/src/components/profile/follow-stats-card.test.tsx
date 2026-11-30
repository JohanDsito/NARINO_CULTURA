import { describe, it, expect, vi } from 'vitest'
import { act, fireEvent, screen } from '@testing-library/react'

import type { FollowItem } from '@/api/artists.api'
import { FollowStatsCard } from '@/components/profile/follow-stats-card'
import { renderWithProviders } from '@/test/render'
import { getButton } from '@/test/queries'

function setup(overrides: { followers?: () => Promise<FollowItem[]>; following?: () => Promise<FollowItem[]>; enabled?: boolean } = {}) {
  const fetchFollowers = vi.fn(overrides.followers ?? (() => Promise.resolve([])))
  const fetchFollowing = vi.fn(overrides.following ?? (() => Promise.resolve([])))
  renderWithProviders(
    <FollowStatsCard
      followersCount={12}
      followersQueryKey={['followers']}
      fetchFollowers={fetchFollowers}
      followingQueryKey={['following']}
      fetchFollowing={fetchFollowing}
      enabled={overrides.enabled ?? true}
    />,
  )
  return { fetchFollowers, fetchFollowing }
}

describe('FollowStatsCard', () => {
  it('muestra el contador de seguidores y no consulta hasta abrir las listas', () => {
    const { fetchFollowers } = setup()
    expect(screen.getByText('12')).toBeInTheDocument()
    expect(fetchFollowers).not.toHaveBeenCalled()
  })

  it('al abrir carga y lista nombre artístico, nombre completo, inicial o foto', async () => {
    setup({
      followers: () =>
        Promise.resolve([
          { id: '1', artistic_name: 'Lia Pintora', avatar_url: 'https://img.test/l.jpg' },
          { id: '2', first_name: 'Juan', last_name: 'Gómez' },
        ]),
    })
    fireEvent.click(getButton(/Ver seguidores/))
    expect(await screen.findByAltText('Lia Pintora')).toHaveAttribute('src', 'https://img.test/l.jpg')
    expect(screen.getByText('Juan Gómez')).toBeInTheDocument()
    expect(screen.getByText('J')).toBeInTheDocument()
    fireEvent.click(getButton(/Ver seguidores/))
    expect(screen.queryByText('Juan Gómez')).not.toBeInTheDocument()
  })

  it('con solo el nombre o solo el apellido usa lo que haya', async () => {
    setup({
      followers: () =>
        Promise.resolve([
          { id: '3', first_name: 'Solo' },
          { id: '4', last_name: 'Apellido' },
          { id: '5' },
        ]),
    })
    fireEvent.click(getButton(/Ver seguidores/))
    expect(await screen.findByText('Solo')).toBeInTheDocument()
    expect(screen.getByText('Apellido')).toBeInTheDocument()
    expect(screen.getByText('S')).toBeInTheDocument()
    expect(screen.getByText('A')).toBeInTheDocument()
    // sin nombre ni apellido: nombre e inicial muestran '?'
    expect(screen.getAllByText('?')).toHaveLength(2)
  })

  it('muestra esqueletos mientras carga', () => {
    setup({ followers: () => new Promise(() => {}) })
    fireEvent.click(getButton(/Ver seguidores/))
    expect(document.querySelectorAll('.animate-pulse').length).toBe(6)
  })

  it('vacío: indica que no hay seguidores', async () => {
    setup()
    fireEvent.click(getButton(/Ver siguiendo/))
    expect(await screen.findByText('No hay siguiendo aún.')).toBeInTheDocument()
  })

  it('error: reintenta una vez y después avisa que el endpoint no está disponible', async () => {
    // La lista reintenta una vez (retry: 1) y TanStack Query espera 1 s antes del reintento: el reloj es falso
    vi.useFakeTimers()
    try {
      const { fetchFollowers } = setup({ followers: () => Promise.reject(new Error('404')) })
      fireEvent.click(getButton(/Ver seguidores/))
      await act(() => vi.advanceTimersByTimeAsync(0))
      expect(fetchFollowers).toHaveBeenCalledTimes(1)
      expect(screen.queryByText(/El servidor aún no tiene este endpoint activo/)).not.toBeInTheDocument()

      await act(() => vi.advanceTimersByTimeAsync(1000))
      expect(fetchFollowers).toHaveBeenCalledTimes(2)
      // TanStack Query avisa a la pantalla con un setTimeout(0) (notifyManager); el reloj falso lo corre 1 ms después
      await act(() => vi.advanceTimersByTimeAsync(1))
      expect(screen.getByText(/El servidor aún no tiene este endpoint activo/)).toBeInTheDocument()
    } finally {
      vi.useRealTimers()
    }
  })

  it('más de 8 elementos: muestra 8 y cuántos faltan', async () => {
    const many = Array.from({ length: 10 }, (_, i) => ({ id: `${i}`, artistic_name: `Artista ${i}` }))
    setup({ following: () => Promise.resolve(many) })
    fireEvent.click(getButton(/Ver siguiendo/))
    expect(await screen.findByText('Artista 7')).toBeInTheDocument()
    expect(screen.queryByText('Artista 8')).not.toBeInTheDocument()
    expect(screen.getByText('y 2 más…')).toBeInTheDocument()
  })

  it('con enabled en falso no consulta aunque se abra', () => {
    const { fetchFollowers } = setup({ enabled: false })
    fireEvent.click(getButton(/Ver seguidores/))
    expect(fetchFollowers).not.toHaveBeenCalled()
  })
})
