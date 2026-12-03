import { describe, expect, it } from 'vitest'
import { render, screen } from '@testing-library/react'

import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card'

describe('CardTitle', () => {
  it('por defecto es un h3', () => {
    render(<CardTitle>Recuperación</CardTitle>)
    expect(screen.getByRole('heading', { level: 3, name: 'Recuperación' })).toHaveClass('text-2xl')
  })

  it('con nivel 2 es un h2, para ir justo bajo el h1 de la página sin saltar niveles', () => {
    render(<CardTitle nivel={2} className="extra">Recuperación</CardTitle>)
    const titulo = screen.getByRole('heading', { level: 2, name: 'Recuperación' })
    expect(titulo).toHaveClass('text-2xl', 'extra')
  })
})

describe('Card', () => {
  it('sin secciones pone su propio relleno; con CardHeader o CardContent el relleno es de ellas (no se suma)', () => {
    const { container } = render(
      <>
        <Card data-testid="suelta">Texto</Card>
        <Card data-testid="con-secciones">
          <CardHeader>Cabecera</CardHeader>
          <CardContent>Contenido</CardContent>
        </Card>
      </>,
    )
    expect(screen.getByTestId('suelta')).toHaveClass('p-5', 'md:p-6')
    // La regla `has-[>.nc-card-seccion]:p-0` anula el relleno cuando hay secciones
    expect(screen.getByTestId('con-secciones')).toHaveClass('has-[>.nc-card-seccion]:p-0')
    expect(screen.getByText('Cabecera')).toHaveClass('nc-card-seccion', 'p-6')
    expect(screen.getByText('Contenido')).toHaveClass('nc-card-seccion', 'p-6', 'pt-0')
    expect(container.querySelectorAll('.nc-card-seccion')).toHaveLength(2)
  })
})
