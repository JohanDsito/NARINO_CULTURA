import { render, screen } from '@testing-library/react'
import { createElement } from 'react'
import { describe, expect, it } from 'vitest'

// Fija la configuración de Testing Library: las consultas por rol NO deben encontrar lo que está oculto a las tecnologías
// de apoyo. Si alguien activa `defaultHidden` (para acelerar las pruebas), un `aria-hidden` roto pasaría sin que nadie lo note.
describe('configuración de Testing Library', () => {
  it('las consultas por rol no encuentran elementos dentro de aria-hidden', () => {
    render(createElement('div', { 'aria-hidden': true }, createElement('button', null, 'Oculto')))

    expect(screen.queryByRole('button', { name: 'Oculto' })).toBeNull()
    // Con la opción explícita sí aparece: el elemento existe, solo está fuera del árbol de accesibilidad
    expect(screen.getByRole('button', { name: 'Oculto', hidden: true })).toBeInTheDocument()
  })

  it('tampoco encuentra lo que está oculto con el atributo hidden o con display: none', () => {
    render(
      createElement(
        'div',
        null,
        createElement('button', { hidden: true }, 'Con atributo'),
        createElement('button', { style: { display: 'none' } }, 'Sin mostrar'),
        createElement('button', null, 'Visible'),
      ),
    )

    expect(screen.queryByRole('button', { name: 'Con atributo' })).toBeNull()
    expect(screen.queryByRole('button', { name: 'Sin mostrar' })).toBeNull()
    expect(screen.getByRole('button', { name: 'Visible' })).toBeInTheDocument()
  })
})
