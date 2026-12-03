import { describe, expect, it } from 'vitest'
import { screen } from '@testing-library/react'

import { PestanasSeccion } from '@/components/layout/pestanas-seccion'
import { PESTANAS_ARTISTAS, PESTANAS_TIENDA } from '@/constants/secciones'
import { renderWithProviders } from '@/test/render'

describe('PestanasSeccion (V-0033)', () => {
  it('Artistas | Músicos: marca la página abierta y enlaza a la otra', () => {
    renderWithProviders(<PestanasSeccion etiqueta="Artistas y músicos" pestanas={PESTANAS_ARTISTAS} />, { route: '/musicians' })
    const nav = screen.getByRole('navigation', { name: 'Artistas y músicos' })
    expect(nav).toBeInTheDocument()
    expect(screen.getByRole('link', { name: 'Músicos' })).toHaveAttribute('aria-current', 'page')
    expect(screen.getByRole('link', { name: 'Artistas' })).not.toHaveAttribute('aria-current')
    expect(screen.getByRole('link', { name: 'Artistas' })).toHaveAttribute('href', '/artists')
  })

  it('Tienda | Subastas: en la tienda, Tienda va marcada', () => {
    renderWithProviders(<PestanasSeccion etiqueta="Tienda y subastas" pestanas={PESTANAS_TIENDA} />, { route: '/marketplace' })
    expect(screen.getByRole('link', { name: 'Tienda' })).toHaveAttribute('aria-current', 'page')
    expect(screen.getByRole('link', { name: 'Subastas' })).toHaveAttribute('href', '/auctions')
  })
})
