import { describe, it, expect, vi, beforeEach } from 'vitest'
import { fireEvent, screen } from '@testing-library/react'

import { Navbar } from '@/components/layout/navbar'
import { useAuthStore } from '@/store/authStore'
import { useThemeStore } from '@/store/themeStore'
import { renderWithProviders } from '@/test/render'
import type { User } from '@/types'

const logout = vi.hoisted(() => vi.fn())
const unread = vi.hoisted(() => ({ value: 0 }))

vi.mock('@/hooks/useAuth', () => ({ useLogout: () => logout }))
vi.mock('@/hooks/useCartCount', () => ({ useCartCount: () => 0 }))
vi.mock('@/hooks/useUnreadNotifications', () => ({ useUnreadNotifications: () => unread.value }))

vi.mock('@/api/artists.api', () => ({ getMyArtistProfile: vi.fn().mockResolvedValue(null) }))
vi.mock('@/api/musicians.api', () => ({ getMyMusicianProfile: vi.fn().mockResolvedValue(null) }))

function signIn(role: User['role'], id = 'u1') {
  useAuthStore.setState({
    isAuthenticated: true,
    user: { id, role, email: 'lucia@test.com', first_name: 'Lucía', last_name: 'Paz', is_verified: true },
  })
}

describe('Navbar: casos de borde', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    localStorage.clear()
    unread.value = 0
    useAuthStore.setState({ isAuthenticated: false, user: null })
    useThemeStore.setState({ theme: 'light' })
  })

  it('el menú de la foto de escritorio cierra la sesión', () => {
    signIn('buyer')
    renderWithProviders(<Navbar />)
    fireEvent.click(screen.getByRole('button', { name: 'Menú de tu cuenta, Lucía' }))
    const salir = screen.getAllByRole('button', { name: 'Cerrar sesión' })
    fireEvent.click(salir[0])
    expect(logout).toHaveBeenCalledTimes(1)
    expect(screen.getByRole('button', { name: 'Menú de tu cuenta, Lucía' })).toHaveAttribute('aria-expanded', 'false')
  })

  it('más de 99 notificaciones sin leer se muestran como 99+', () => {
    signIn('buyer')
    unread.value = 150
    renderWithProviders(<Navbar />)
    expect(screen.getByText('99+')).toBeInTheDocument()
    expect(screen.getByRole('link', { name: 'Notificaciones, 150 sin leer' })).toBeInTheDocument()
  })

  it('en modo oscuro el botón de tema cambia de ícono y vuelve al claro', () => {
    useThemeStore.setState({ theme: 'dark' })
    renderWithProviders(<Navbar />)
    fireEvent.click(screen.getByRole('button', { name: 'Cambiar modo de color' }))
    expect(useThemeStore.getState().theme).toBe('light')
  })

  it('sin sesión, aunque quede un usuario guardado, no muestra el menú de la cuenta', () => {
    useAuthStore.setState({ isAuthenticated: false, user: { id: 'u1', role: 'buyer' } as User })
    renderWithProviders(<Navbar />)
    expect(screen.queryByRole('button', { name: /Menú de tu cuenta/ })).not.toBeInTheDocument()
    expect(screen.getAllByRole('link', { name: 'Iniciar sesión' }).length).toBeGreaterThan(0)
  })

  it('menú móvil sin sesión: ofrece Iniciar sesión y se cierra al elegirlo', () => {
    renderWithProviders(<Navbar />)
    fireEvent.click(screen.getByRole('button', { name: 'Abrir menú' }))
    const logins = screen.getAllByRole('link', { name: 'Iniciar sesión' })
    expect(logins.length).toBeGreaterThan(0)
    fireEvent.click(logins[logins.length - 1])
    expect(screen.getByRole('button', { name: 'Abrir menú' })).toBeInTheDocument()
  })

  it('menú móvil con sesión: "Cerrar sesión" cierra el menú y la sesión', () => {
    signIn('buyer')
    renderWithProviders(<Navbar />)
    fireEvent.click(screen.getByRole('button', { name: 'Abrir menú' }))
    // El menú de la cuenta va arriba del menú móvil
    expect(screen.getByRole('list', { name: 'Tu cuenta' })).toBeInTheDocument()
    const buttons = screen.getAllByRole('button', { name: /Cerrar sesión/ })
    fireEvent.click(buttons[buttons.length - 1])
    expect(logout).toHaveBeenCalled()
    expect(screen.getByRole('button', { name: 'Abrir menú' })).toBeInTheDocument()
  })
})
