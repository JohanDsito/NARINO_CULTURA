import { describe, it, expect, vi } from 'vitest'
import { fireEvent, render, screen } from '@testing-library/react'

import { Pager } from './pager'

describe('Pager', () => {
  it('con una sola página no se muestra', () => {
    const { container } = render(<Pager page={1} hasPrev={false} hasNext={false} onChange={vi.fn()} />)
    expect(container).toBeEmptyDOMElement()
  })

  it('va a la página anterior o a la siguiente, y apaga lo que no existe', () => {
    const onChange = vi.fn()
    render(<Pager page={2} hasPrev hasNext={false} onChange={onChange} />)
    expect(screen.getByText('Página 2')).toBeInTheDocument()
    expect(screen.getByRole('button', { name: 'Siguiente →' })).toBeDisabled()
    fireEvent.click(screen.getByRole('button', { name: '← Anterior' }))
    expect(onChange).toHaveBeenCalledWith(1)
  })

  it('avanza a la siguiente', () => {
    const onChange = vi.fn()
    render(<Pager page={1} hasPrev={false} hasNext onChange={onChange} />)
    fireEvent.click(screen.getByRole('button', { name: 'Siguiente →' }))
    expect(onChange).toHaveBeenCalledWith(2)
  })
})
