import { describe, it, expect } from 'vitest'
import { render, screen } from '@testing-library/react'

import { FotoCompleta } from '@/components/ui/foto-completa'

describe('FotoCompleta', () => {
  it('pone la foto entera sobre una copia chica y difuminada que no lee el lector de pantalla', () => {
    const { container } = render(
      <FotoCompleta src="/grande.jpg" fondoSrc="/chica.jpg" alt="Jarrón" loading="lazy" className="h-48" />,
    )
    const foto = screen.getByRole('img', { name: 'Jarrón' })
    expect(foto).toHaveAttribute('src', '/grande.jpg')
    expect(foto).toHaveClass('object-contain')
    const fondo = container.querySelector('[data-fondo-foto]') as HTMLImageElement
    expect(fondo).toHaveAttribute('src', '/chica.jpg')
    expect(fondo).toHaveAttribute('aria-hidden', 'true')
    expect(fondo).toHaveAttribute('loading', 'lazy')
    expect(container.firstChild).toHaveClass('h-48')
  })

  it('sin imagen para el fondo usa la misma foto', () => {
    const { container } = render(<FotoCompleta src="/obra.jpg" alt="Obra" fotoClassName="rounded" />)
    expect(container.querySelector('[data-fondo-foto]')).toHaveAttribute('src', '/obra.jpg')
    expect(screen.getByRole('img', { name: 'Obra' })).toHaveClass('rounded')
  })
})
