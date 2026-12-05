import { beforeEach, describe, expect, it, vi } from 'vitest'
import { fireEvent, screen, waitFor, within } from '@testing-library/react'

import { getMyArtistProfile } from '@/api/artists.api'
import { getMyMusicianProfile } from '@/api/musicians.api'
import { AccountMenu, AccountMenuMovil } from '@/components/layout/account-menu'
import { renderWithProviders } from '@/test/render'
import type { User } from '@/types'

const logout = vi.hoisted(() => vi.fn())
vi.mock('@/hooks/useAuth', () => ({ useLogout: () => logout }))
vi.mock('@/api/artists.api', () => ({ getMyArtistProfile: vi.fn() }))
vi.mock('@/api/musicians.api', () => ({ getMyMusicianProfile: vi.fn() }))

const artistico = vi.mocked(getMyArtistProfile)
const musical = vi.mocked(getMyMusicianProfile)

function cuenta(role: User['role'], extra: Partial<User> = {}): User {
  return { id: 'u1', email: 'lucia.paz@test.com', first_name: 'Lucía María', last_name: 'Paz', role, is_verified: true, ...extra }
}

function abrir(nombre = 'Lucía') {
  const boton = screen.getByRole('button', { name: `Menú de tu cuenta, ${nombre}` })
  fireEvent.click(boton)
  return boton
}

const opciones = () => screen.getAllByRole('link').map((a) => [a.textContent, a.getAttribute('href')])

describe('AccountMenu (#512)', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    localStorage.clear()
    artistico.mockResolvedValue(null)
    musical.mockResolvedValue(null)
  })

  it('cerrado por defecto; el botón dice de quién es la cuenta y abre el menú', () => {
    renderWithProviders(<AccountMenu user={cuenta('buyer')} />)
    const boton = screen.getByRole('button', { name: 'Menú de tu cuenta, Lucía' })
    expect(boton).toHaveAttribute('aria-expanded', 'false')
    expect(screen.queryByRole('link')).not.toBeInTheDocument()
    fireEvent.click(boton)
    expect(boton).toHaveAttribute('aria-expanded', 'true')
    expect(document.getElementById(boton.getAttribute('aria-controls')!)).toBeInTheDocument()
    fireEvent.click(boton)
    expect(boton).toHaveAttribute('aria-expanded', 'false')
  })

  it('comprador: Mi perfil, Mis pedidos y Favoritos; sin foto muestra su inicial', () => {
    renderWithProviders(<AccountMenu user={cuenta('buyer')} />)
    expect(screen.getByText('L')).toBeInTheDocument()
    abrir()
    expect(opciones()).toEqual([
      ['Mi perfil', '/profile'],
      ['Mis pedidos', '/orders'],
      ['Favoritos', '/favorites'],
    ])
    // A quien compra no se le consultan perfiles de artista
    expect(artistico).not.toHaveBeenCalled()
    expect(musical).not.toHaveBeenCalled()
  })

  it('gestor cultural: Mi perfil y Eventos; administrador: Mi perfil y el panel de administración', () => {
    const { unmount } = renderWithProviders(<AccountMenu user={cuenta('cultural_manager')} />)
    abrir()
    expect(opciones()).toEqual([
      ['Mi perfil', '/profile'],
      ['Eventos', '/events'],
    ])
    unmount()
    renderWithProviders(<AccountMenu user={cuenta('admin')} />)
    abrir()
    expect(opciones()).toEqual([
      ['Mi perfil', '/profile'],
      ['Panel de administración', '/admin/dashboard'],
    ])
  })

  it('artista sin perfil musical: su panel, perfil artístico, pagos y datos de pago, con la foto de su perfil', async () => {
    artistico.mockResolvedValue({ profile_image_url: 'https://cdn.test/artista.jpg' } as Awaited<
      ReturnType<typeof getMyArtistProfile>
    >)
    const { container } = renderWithProviders(<AccountMenu user={cuenta('artist')} />)
    await waitFor(() => expect(container.querySelector('img')).toHaveAttribute('src', 'https://cdn.test/artista.jpg'))
    abrir()
    expect(opciones()).toEqual([
      ['Mi perfil', '/profile'],
      ['Mi panel', '/dashboard'],
      ['Perfil artístico', '/dashboard/profile'],
      ['Mis pagos', '/dashboard/payouts'],
      ['Datos de pago', '/dashboard/profile#datos-de-pago'],
      ['Envíos', '/dashboard/profile#envios'],
    ])
  })

  it('artista con perfil musical: suma «Perfil musical» y usa su foto si no hay otra', async () => {
    musical.mockResolvedValue({ profile_image_url: 'https://cdn.test/musico.jpg' } as Awaited<
      ReturnType<typeof getMyMusicianProfile>
    >)
    const { container } = renderWithProviders(<AccountMenu user={cuenta('artist')} />)
    await waitFor(() => expect(container.querySelector('img')).toHaveAttribute('src', 'https://cdn.test/musico.jpg'))
    abrir()
    expect(screen.getByRole('link', { name: 'Perfil musical' })).toHaveAttribute('href', '/dashboard/musician/profile')
  })

  it('la foto de la cuenta manda sobre la de los perfiles', async () => {
    artistico.mockResolvedValue({ profile_image_url: 'https://cdn.test/artista.jpg' } as Awaited<
      ReturnType<typeof getMyArtistProfile>
    >)
    const { container } = renderWithProviders(
      <AccountMenu user={cuenta('artist', { avatar_url: 'https://cdn.test/cuenta.jpg' })} />,
    )
    await waitFor(() => expect(artistico).toHaveBeenCalled())
    expect(container.querySelector('img')).toHaveAttribute('src', 'https://cdn.test/cuenta.jpg')
  })

  it('sin nombre usa lo que va antes de la @ del correo, y su inicial', () => {
    renderWithProviders(<AccountMenu user={cuenta('buyer', { first_name: '  ' })} />)
    expect(screen.getByRole('button', { name: 'Menú de tu cuenta, lucia.paz' })).toBeInTheDocument()
    renderWithProviders(<AccountMenu user={cuenta('buyer', { first_name: '' })} />)
    expect(screen.getAllByText('L').length).toBeGreaterThan(0)
  })

  it('Esc cierra el menú y devuelve el foco al botón; otra tecla no', () => {
    renderWithProviders(<AccountMenu user={cuenta('buyer')} />)
    const boton = abrir()
    fireEvent.keyDown(document, { key: 'Tab' })
    expect(boton).toHaveAttribute('aria-expanded', 'true')
    fireEvent.keyDown(document, { key: 'Escape' })
    expect(boton).toHaveAttribute('aria-expanded', 'false')
    expect(boton).toHaveFocus()
  })

  it('tocar fuera lo cierra; tocar dentro no', () => {
    renderWithProviders(<AccountMenu user={cuenta('buyer')} />)
    const boton = abrir()
    fireEvent.pointerDown(screen.getByRole('link', { name: 'Mi perfil' }))
    expect(boton).toHaveAttribute('aria-expanded', 'true')
    fireEvent.pointerDown(document.body)
    expect(boton).toHaveAttribute('aria-expanded', 'false')
  })

  it('elegir una opción navega y cierra el menú', () => {
    renderWithProviders(<AccountMenu user={cuenta('buyer')} />)
    const boton = abrir()
    fireEvent.click(screen.getByRole('link', { name: 'Mis pedidos' }))
    expect(screen.getByTestId('location')).toHaveTextContent('/orders')
    expect(boton).toHaveAttribute('aria-expanded', 'false')
  })

  it('«Cerrar sesión» cierra el menú y la sesión', () => {
    renderWithProviders(<AccountMenu user={cuenta('buyer')} />)
    const boton = abrir()
    fireEvent.click(screen.getByRole('button', { name: 'Cerrar sesión' }))
    expect(logout).toHaveBeenCalledTimes(1)
    expect(boton).toHaveAttribute('aria-expanded', 'false')
  })
})

describe('AccountMenuMovil (#512)', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    artistico.mockResolvedValue(null)
    musical.mockResolvedValue(null)
  })

  it('muestra la foto, el nombre y las opciones; elegir una avisa para cerrar el menú', () => {
    const onElegir = vi.fn()
    renderWithProviders(<AccountMenuMovil user={cuenta('cultural_manager')} onElegir={onElegir} />)
    expect(screen.getByText('Lucía')).toBeInTheDocument()
    const lista = within(screen.getByRole('list', { name: 'Tu cuenta' }))
    fireEvent.click(lista.getByRole('link', { name: 'Mi perfil' }))
    expect(onElegir).toHaveBeenCalledTimes(1)
    expect(screen.getByTestId('location')).toHaveTextContent('/profile')
    fireEvent.click(lista.getByRole('button', { name: 'Cerrar sesión' }))
    expect(onElegir).toHaveBeenCalledTimes(2)
    expect(logout).toHaveBeenCalledTimes(1)
  })
})
