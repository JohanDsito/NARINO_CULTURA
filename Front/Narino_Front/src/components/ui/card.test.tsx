import { describe, expect, it } from 'vitest'
import { render, screen } from '@testing-library/react'

import { CardTitle } from '@/components/ui/card'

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
