import { describe, it, expect, vi, beforeEach } from 'vitest'
import { screen } from '@testing-library/react'

import HomePage from '@/pages/home/HomePage'
import { useAuthStore } from '@/store/authStore'
import { renderWithProviders } from '@/test/render'
import type { User } from '@/types'

vi.mock('@/api/recommendations.api', () => ({
  getRecommendations: vi.fn().mockResolvedValue({ artworks: [], events: [] }),
}))

vi.mock('@/components/events/event-calendar', () => ({
  EventCalendar: ({ showCreateButton }: { showCreateButton: boolean }) => <div>calendario:{String(showCreateButton)}</div>,
}))

function signIn(user: Partial<User> | null) {
  useAuthStore.setState({ user: user as User | null, isAuthenticated: Boolean(user) })
}

describe('HomePage', () => {
  beforeEach(() => {
    localStorage.clear()
    signIn(null)
  })

  it('invitado: ofrece iniciar sesión y crear cuenta, y las cuatro secciones', async () => {
    renderWithProviders(<HomePage />)
    // Consultas de texto + closest('a'): getByRole calcula nombres accesibles de toda la página y con carga tardaba más que el tiempo de espera
    expect(screen.getByText('Nariño Cultura', { selector: 'h1' })).toBeInTheDocument()
    expect(screen.getByText('Iniciar sesión').closest('a')).toHaveAttribute('href', '/login')
    expect(screen.getByText('Crear cuenta').closest('a')).toHaveAttribute('href', '/register')
    expect(screen.queryByText('Ir a mi panel')).not.toBeInTheDocument()
    expect(screen.getByText(/Ver catálogo/).closest('a')).toHaveAttribute('href', '/artworks')
    expect(screen.getByText(/Ver tienda/).closest('a')).toHaveAttribute('href', '/marketplace')
    expect(screen.getByText(/Ver subastas/).closest('a')).toHaveAttribute('href', '/auctions')
    expect(screen.getByText(/Ver eventos/).closest('a')).toHaveAttribute('href', '/events')
    expect(screen.getByAltText(/Carnaval de Negros y Blancos/)).toBeInTheDocument()
    expect(await screen.findByText('calendario:false')).toBeInTheDocument()
  })

  it.each([
    ['admin', { id: 'u1' }, '/admin/dashboard', 'true'],
    ['cultural_manager', { id: 'u1' }, '/events', 'true'],
    ['buyer', { id: 'u1' }, '/marketplace', 'false'],
    ['artist', { id: 'u1' }, '/dashboard', 'false'],
    ['artist', {}, '/dashboard', 'false'],
  ])('con sesión como %s (%o) el botón lleva a %s y el calendario permite crear = %s', async (role, extra, path, canCreate) => {
    signIn({ role: role as User['role'], ...extra })
    renderWithProviders(<HomePage />)
    expect(screen.getByText('Ir a mi panel').closest('a')).toHaveAttribute('href', path)
    expect(screen.queryByText('Iniciar sesión')).not.toBeInTheDocument()
    expect(await screen.findByText(`calendario:${canCreate}`)).toBeInTheDocument()
  })

  it('una artista con disciplina elegida va a su panel de perfil', () => {
    localStorage.setItem('artist_discipline_u1', 'pintor')
    signIn({ role: 'artist', id: 'u1' })
    renderWithProviders(<HomePage />)
    expect(screen.getByText('Ir a mi panel').closest('a')).toHaveAttribute('href', '/dashboard/profile')
  })
})
