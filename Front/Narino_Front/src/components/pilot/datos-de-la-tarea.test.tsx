import { describe, expect, it } from 'vitest'
import { render as renderBase, screen, within } from '@testing-library/react'
import type { ReactElement } from 'react'
import { MemoryRouter } from 'react-router-dom'

import { DatosDeLaTarea } from '@/components/pilot/datos-de-la-tarea'
import type { DatosTarea } from '@/pilot/guia'

// «Ver la obra» es un enlace del router
const render = (ui: ReactElement) => renderBase(<MemoryRouter>{ui}</MemoryRouter>)

const vacio: DatosTarea = { items: [], notes: [], payment: null, links: [], page: null }

// Lo que manda el backend para la T5 en el sandbox de Wompi (`pilot_task_data.py`)
const PAGO: DatosTarea = {
  items: [{ label: 'Obra', value: 'Cuy de barro' }],
  notes: ['Al pagar, Wompi te devuelve a la plataforma. Espera unos segundos hasta que diga «¡Pago confirmado!».'],
  payment: {
    title: 'Pago de prueba: no se cobra dinero real',
    items: [
      { label: 'Número de tarjeta', value: '4242 4242 4242 4242' },
      { label: 'Vencimiento', value: 'Cualquier fecha futura, por ejemplo 12/30' },
    ],
    notes: ['Wompi se abre en otra página, donde no ves estos datos. La tarjeta es 4242 cuatro veces; la fecha y el CVC, los que quieras.'],
  },
  links: [],
  page: { label: 'Ver la obra', path: '/artworks/a1b2' },
}

describe('DatosDeLaTarea', () => {
  it('muestra los pares de la T4 con su etiqueta', () => {
    render(<DatosDeLaTarea datos={{ ...vacio, items: [{ label: 'Género', value: 'Salsa' }, { label: 'Ciudad', value: 'Pasto' }] }} />)
    const caja = screen.getByRole('region', { name: 'Datos para esta tarea' })
    expect(within(caja).getByText('Género:')).toBeInTheDocument()
    expect(within(caja).getByText('Salsa')).toBeInTheDocument()
    expect(within(caja).getByText('Pasto')).toBeInTheDocument()
    expect(within(caja).queryByRole('group')).not.toBeInTheDocument()
    expect(within(caja).queryByRole('list')).not.toBeInTheDocument()
  })

  it('muestra el pago de prueba de la T5 en su propio recuadro, con lo que pasa al volver', () => {
    render(<DatosDeLaTarea datos={PAGO} />)
    const pago = screen.getByRole('group', { name: 'Pago de prueba: no se cobra dinero real' })
    expect(within(pago).getByText('4242 4242 4242 4242')).toBeInTheDocument()
    expect(within(pago).getByText('Cualquier fecha futura, por ejemplo 12/30')).toBeInTheDocument()
    expect(within(pago).getByText(/Wompi se abre en otra página/)).toBeInTheDocument()
    expect(screen.getByText('Cuy de barro')).toBeInTheDocument()
    expect(screen.getByText(/Espera unos segundos hasta que diga «¡Pago confirmado!»/)).toBeInTheDocument()
    expect(screen.getByRole('link', { name: 'Ver la obra' })).toHaveAttribute('href', '/artworks/a1b2')
  })

  it.each(['//otro.sitio/artworks/a1', 'https://otro.sitio/artworks/a1'])('no enlaza una pantalla que no es de esta web: %s', (path) => {
    render(<DatosDeLaTarea datos={{ ...vacio, page: { label: 'Ver la obra', path } }} />)
    expect(screen.queryByRole('link', { name: 'Ver la obra' })).not.toBeInTheDocument()
  })

  it('enlaza el material de ejemplo para descargar, y solo si es http(s)', () => {
    render(
      <DatosDeLaTarea
        datos={{
          ...vacio,
          notes: ['Usa una imagen de tu computador.'],
          links: [
            { label: 'Imagen de ejemplo 1', url: 'https://narinocultura.uk/material-piloto/obra-ejemplo-1.jpg' },
            { label: 'Peligroso', url: 'javascript:alert(1)' },
          ],
        }}
      />,
    )
    expect(screen.getByText('Usa una imagen de tu computador.')).toBeInTheDocument()
    const enlace = screen.getByRole('link', { name: 'Imagen de ejemplo 1' })
    expect(enlace).toHaveAttribute('href', 'https://narinocultura.uk/material-piloto/obra-ejemplo-1.jpg')
    expect(enlace).toHaveAttribute('target', '_blank')
    expect(enlace).toHaveAttribute('rel', 'noopener noreferrer')
    expect(screen.queryByRole('link', { name: 'Peligroso' })).not.toBeInTheDocument()
  })
})
