import { render, screen } from '@testing-library/react'
import { createElement } from 'react'
import { describe, expect, it } from 'vitest'

import { findButton, getButton, getLink } from '@/test/queries'

// Las consultas dirigidas deben comportarse como `getByRole` con lo oculto: si un botón queda dentro de `aria-hidden`,
// la prueba tiene que fallar, no hacer clic en algo que una persona con lector de pantalla no puede alcanzar.
describe('consultas dirigidas (src/test/queries)', () => {
  it('encuentran el botón y el enlace visibles por su texto, aunque esté dentro de otro elemento', () => {
    render(
      createElement(
        'div',
        null,
        createElement('button', null, createElement('span', null, 'Guardar')),
        createElement('a', { href: '/x' }, 'Ver más'),
      ),
    )

    expect(getButton('Guardar')).toHaveTextContent('Guardar')
    expect(getLink('Ver más')).toHaveAttribute('href', '/x')
  })

  it('no encuentran lo que está oculto a las tecnologías de apoyo', () => {
    render(
      createElement(
        'div',
        null,
        createElement('div', { 'aria-hidden': true }, createElement('button', null, 'Oculto')),
        createElement('button', { hidden: true }, 'Con atributo'),
        createElement('a', { href: '/y', style: { display: 'none' } }, 'Sin mostrar'),
      ),
    )

    expect(() => getButton('Oculto')).toThrow('Se esperaba un <button> con el texto Oculto y hay 0')
    expect(() => getButton('Con atributo')).toThrow('hay 0')
    expect(() => getLink('Sin mostrar')).toThrow('hay 0')
  })

  it('con dos botones del mismo texto fallan en vez de elegir uno', () => {
    render(createElement('div', null, createElement('button', null, 'Repetido'), createElement('button', null, 'Repetido')))

    expect(() => getButton('Repetido')).toThrow('Se esperaba un <button> con el texto Repetido y hay 2')
  })

  it('findButton espera a que el botón aparezca', async () => {
    render(createElement('div', null, createElement('button', null, 'Listo')))

    await expect(findButton('Listo')).resolves.toHaveTextContent('Listo')
    expect(screen.getByText('Listo').tagName).toBe('BUTTON')
  })
})
