import { describe, it, expect, vi, beforeEach } from 'vitest'
import { fireEvent, screen } from '@testing-library/react'

import { getMyMusicianProfile } from '@/api/musicians.api'
import { AnadirObraMenu } from '@/components/artworks/anadir-obra-menu'
import { renderWithProviders } from '@/test/render'
import type { MusicianProfile } from '@/types'

vi.mock('@/api/musicians.api', () => ({ getMyMusicianProfile: vi.fn() }))
const mockedPerfil = vi.mocked(getMyMusicianProfile)

function abrir() {
  fireEvent.click(screen.getByRole('button', { name: /Añadir obra/ }))
}

describe('AnadirObraMenu', () => {
  beforeEach(() => {
    mockedPerfil.mockReset()
  })

  it('cerrado no pregunta nada; al abrirlo ofrece obra de arte u obra musical', async () => {
    mockedPerfil.mockResolvedValue({ slug: 'yo' } as MusicianProfile)
    renderWithProviders(<AnadirObraMenu />)
    const boton = screen.getByRole('button', { name: /Añadir obra/ })
    expect(boton).toHaveAttribute('aria-expanded', 'false')
    expect(mockedPerfil).not.toHaveBeenCalled()

    abrir()
    expect(boton).toHaveAttribute('aria-expanded', 'true')
    expect(screen.getByText('¿Qué quieres añadir?')).toBeInTheDocument()
    expect(screen.getByRole('link', { name: /Obra de arte/ })).toHaveAttribute('href', '/dashboard/artworks/new')
    expect(await screen.findByText('Canción, video, presentación en vivo o podcast')).toBeInTheDocument()
    expect(screen.getByRole('link', { name: /Obra musical/ })).toHaveAttribute('href', '/dashboard/musician/works/new')
  })

  it('sin perfil de músico, la opción musical lleva a crearlo primero', async () => {
    mockedPerfil.mockResolvedValue(null)
    renderWithProviders(<AnadirObraMenu />)
    abrir()
    expect(await screen.findByText('Primero crea tu perfil de músico; después añades la obra.')).toBeInTheDocument()
    expect(screen.getByRole('link', { name: /Obra musical/ })).toHaveAttribute('href', '/dashboard/musician/profile')
  })

  it('se cierra con Escape, con un clic fuera o con el mismo botón; un clic dentro no lo cierra', () => {
    mockedPerfil.mockResolvedValue({ slug: 'yo' } as MusicianProfile)
    renderWithProviders(<AnadirObraMenu />)
    abrir()
    fireEvent.keyDown(document, { key: 'Enter' })
    fireEvent.mouseDown(screen.getByText('¿Qué quieres añadir?'))
    expect(screen.getByText('¿Qué quieres añadir?')).toBeInTheDocument()
    fireEvent.keyDown(document, { key: 'Escape' })
    expect(screen.queryByText('¿Qué quieres añadir?')).not.toBeInTheDocument()

    abrir()
    fireEvent.mouseDown(document.body)
    expect(screen.queryByText('¿Qué quieres añadir?')).not.toBeInTheDocument()

    abrir()
    abrir()
    expect(screen.queryByText('¿Qué quieres añadir?')).not.toBeInTheDocument()
  })
})
