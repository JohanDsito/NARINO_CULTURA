import { describe, it, expect, vi, beforeEach } from 'vitest'
import { fireEvent, screen } from '@testing-library/react'

import EventsPage from '@/pages/events/EventsPage'
import { useAuthStore } from '@/store/authStore'
import { renderWithProviders } from '@/test/render'
import type { User } from '@/types'

vi.mock('@/components/events', () => ({
  EventCalendar: ({ showCreateButton, conEncabezado }: { showCreateButton: boolean; conEncabezado?: boolean }) => (
    <div>
      calendario:{String(showCreateButton)}
      {conEncabezado === false ? '' : ' con-encabezado'}
    </div>
  ),
  EventsList: () => <div>lista</div>,
}))

describe('EventsPage', () => {
  beforeEach(() => useAuthStore.setState({ user: null }))

  it.each([
    ['admin', 'true'],
    ['cultural_manager', 'true'],
    ['buyer', 'false'],
    ['artist', 'false'],
  ])('rol %s: ofrece crear eventos = %s', (role, expected) => {
    useAuthStore.setState({ user: { id: 'u', email: 'a@b.c', first_name: 'A', last_name: 'B', role } as User })
    renderWithProviders(<EventsPage />)
    expect(screen.getByText(`calendario:${expected}`, { exact: true })).toBeInTheDocument()
  })

  it('invitado: no ofrece crear', () => {
    renderWithProviders(<EventsPage />)
    expect(screen.getByText('calendario:false')).toBeInTheDocument()
  })

  it('arranca en calendario y cambia a lista y de vuelta, como en la app', () => {
    renderWithProviders(<EventsPage />)
    const group = screen.getByRole('group', { name: 'Ver la agenda como' })
    expect(group).toHaveTextContent('CalendarioLista')
    expect(screen.getByText('Calendario').closest('button')).toHaveAttribute('aria-pressed', 'true')
    fireEvent.click(screen.getByText('Lista'))
    expect(screen.getByText('lista')).toBeInTheDocument()
    expect(screen.queryByText(/^calendario:/)).not.toBeInTheDocument()
    expect(screen.getByText('Lista').closest('button')).toHaveAttribute('aria-pressed', 'true')
    fireEvent.click(screen.getByText('Calendario'))
    expect(screen.getByText('calendario:false')).toBeInTheDocument()
  })

  it('tiene un solo h1 «Eventos» en las dos vistas, y el calendario no repite su título', () => {
    renderWithProviders(<EventsPage />)
    expect(screen.getByRole('heading', { level: 1, name: 'Eventos' })).toBeInTheDocument()
    expect(screen.queryByText(/con-encabezado/)).not.toBeInTheDocument()
    fireEvent.click(screen.getByText('Lista'))
    expect(screen.getByRole('heading', { level: 1, name: 'Eventos' })).toBeInTheDocument()
  })
})
