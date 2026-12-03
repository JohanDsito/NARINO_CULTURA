import { describe, expect, it } from 'vitest'
import { fireEvent, render, screen } from '@testing-library/react'

import { FotoAmpliable } from '@/components/ui/foto-ampliable'

const foto = <img src="https://cdn.example.com/ana.jpg" alt="Ana" />

describe('FotoAmpliable (V-0034)', () => {
  it('sin foto se ve igual y no es un botón', () => {
    render(
      <FotoAmpliable src="" nombre="Ana">
        <span>A</span>
      </FotoAmpliable>,
    )
    expect(screen.getByText('A')).toBeInTheDocument()
    expect(screen.queryByRole('button')).not.toBeInTheDocument()
  })

  it('con foto abre el visor; Esc lo cierra y el foco vuelve a la foto', () => {
    render(
      <FotoAmpliable src="https://cdn.example.com/ana.jpg" nombre="Ana">
        {foto}
      </FotoAmpliable>,
    )
    const boton = screen.getByRole('button', { name: 'Ver foto de perfil de Ana' })
    boton.focus()
    fireEvent.click(boton)
    const visor = screen.getByRole('dialog', { name: 'Foto de perfil de Ana' })
    expect(visor).toHaveAttribute('aria-modal', 'true')
    expect(screen.getByRole('img', { name: 'Foto de perfil de Ana' })).toHaveAttribute('src', 'https://cdn.example.com/ana.jpg')
    const cerrar = screen.getByRole('button', { name: 'Cerrar' })
    expect(cerrar).toHaveFocus()

    // Tab no sale del visor; otra tecla no hace nada
    fireEvent.keyDown(document, { key: 'Tab' })
    expect(cerrar).toHaveFocus()
    fireEvent.keyDown(document, { key: 'a' })
    expect(screen.getByRole('dialog')).toBeInTheDocument()

    fireEvent.keyDown(document, { key: 'Escape' })
    expect(screen.queryByRole('dialog')).not.toBeInTheDocument()
    expect(boton).toHaveFocus()
  })

  it('el visor va directo en el body: un contenedor con transform no lo deja debajo de la barra', () => {
    // Las tarjetas animadas tienen transform, y un fixed dentro de ellas queda atrapado en su capa: la barra
    // superior (z-50) lo tapaba, con la X incluida
    const { container } = render(
      <div style={{ transform: 'translateY(0)' }}>
        <FotoAmpliable src="https://cdn.example.com/ana.jpg" nombre="Ana">
          {foto}
        </FotoAmpliable>
      </div>,
    )
    fireEvent.click(screen.getByRole('button', { name: 'Ver foto de perfil de Ana' }))
    const visor = screen.getByRole('dialog', { name: 'Foto de perfil de Ana' })
    expect(visor.parentElement).toBe(document.body)
    expect(container.contains(visor)).toBe(false)
  })

  it('se cierra con la X o tocando fuera, pero no tocando la foto', () => {
    render(
      <FotoAmpliable src="https://cdn.example.com/ana.jpg" nombre="Ana">
        {foto}
      </FotoAmpliable>,
    )
    const abrir = () => fireEvent.click(screen.getByRole('button', { name: 'Ver foto de perfil de Ana' }))
    abrir()
    fireEvent.click(screen.getByRole('img', { name: 'Foto de perfil de Ana' }))
    expect(screen.getByRole('dialog')).toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: 'Cerrar' }))
    expect(screen.queryByRole('dialog')).not.toBeInTheDocument()
    abrir()
    fireEvent.click(screen.getByRole('dialog'))
    expect(screen.queryByRole('dialog')).not.toBeInTheDocument()
  })
})
