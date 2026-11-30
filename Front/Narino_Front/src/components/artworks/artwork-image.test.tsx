import { describe, it, expect } from 'vitest'
import { fireEvent, render, screen } from '@testing-library/react'

import { ArtworkImage } from '@/components/artworks/artwork-image'

describe('ArtworkImage', () => {
  it('con foto la muestra', () => {
    render(<ArtworkImage src="https://img.test/obra.jpg" alt="Obra" />)
    expect(screen.getByAltText('Obra')).toHaveAttribute('src', 'https://img.test/obra.jpg')
    expect(screen.getByAltText('Obra')).toHaveAttribute('loading', 'lazy')
  })

  it('una foto de Cloudinary se pide optimizada y, si es la principal, con prioridad y sin diferir', () => {
    render(<ArtworkImage src="https://res.cloudinary.com/demo/artworks/a" alt="Principal" width={1000} priority />)
    const img = screen.getByAltText('Principal')
    expect(img).toHaveAttribute('src', 'https://res.cloudinary.com/demo/image/upload/f_auto,q_auto,w_1000/artworks/a')
    expect(img).toHaveAttribute('loading', 'eager')
    expect(img).toHaveAttribute('fetchpriority', 'high')
  })

  it('con sizes ofrece varios tamaños para que el teléfono baje uno chico; sin sizes, uno solo', () => {
    const { rerender } = render(<ArtworkImage src="https://res.cloudinary.com/demo/a" alt="Varias" sizes="100vw" />)
    expect(screen.getByAltText('Varias')).toHaveAttribute('sizes', '100vw')
    expect(screen.getByAltText('Varias').getAttribute('srcset')).toContain('w_400/a 400w')
    rerender(<ArtworkImage src="https://res.cloudinary.com/demo/a" alt="Varias" />)
    expect(screen.getByAltText('Varias')).not.toHaveAttribute('srcset')
  })

  it('sin foto muestra el recuadro con la paleta', () => {
    render(<ArtworkImage src={null} alt="Sin foto" />)
    expect(screen.getByRole('img', { name: 'Sin foto' })).toBeInTheDocument()
    expect(screen.queryByAltText('Sin foto')).not.toBeInTheDocument()
  })

  it('si la foto no carga cambia al recuadro', () => {
    render(<ArtworkImage src="https://img.test/rota.jpg" alt="Rota" />)
    fireEvent.error(screen.getByAltText('Rota'))
    expect(screen.queryByAltText('Rota')).not.toBeInTheDocument()
    expect(screen.getByRole('img', { name: 'Rota' })).toBeInTheDocument()
  })
})