import { render, screen } from '@testing-library/react'
import { describe, expect, it } from 'vitest'

import { FormField } from './form-field'

describe('FormField', () => {
  it('pone la etiqueta en bloque, arriba del control, aunque el control sea angosto', () => {
    render(
      <FormField id="codigo" label="Código de entrega que te muestra el comprador">
        <input id="codigo" className="w-40" />
      </FormField>,
    )
    const etiqueta = screen.getByText('Código de entrega que te muestra el comprador')
    expect(etiqueta).toHaveClass('block')
    expect(screen.getByLabelText('Código de entrega que te muestra el comprador')).toHaveAttribute('id', 'codigo')
  })

  it('muestra el error en lugar de la ayuda', () => {
    const { rerender } = render(
      <FormField id="c" label="Código" hint="Seis letras y números">
        <input id="c" />
      </FormField>,
    )
    expect(screen.getByText('Seis letras y números')).toBeInTheDocument()
    rerender(
      <FormField id="c" label="Código" hint="Seis letras y números" error="Escribe el código de entrega.">
        <input id="c" />
      </FormField>,
    )
    expect(screen.getByText('Escribe el código de entrega.')).toBeInTheDocument()
    expect(screen.queryByText('Seis letras y números')).not.toBeInTheDocument()
  })
})
