import { describe, it, expect, vi } from 'vitest'
import { fireEvent, render, screen } from '@testing-library/react'

import { AdminPageHeader } from '@/components/admin/admin-page-header'
import { FiltroSegmentado } from '@/components/admin/filtro-segmentado'

describe('AdminPageHeader', () => {
  it('título principal, línea de contexto y acciones', () => {
    render(<AdminPageHeader title="Usuarios" subtitle="5 usuarios registrados" actions={<button>Crear cuenta</button>} />)
    expect(screen.getByRole('heading', { level: 1, name: 'Usuarios' })).toBeInTheDocument()
    expect(screen.getByText('5 usuarios registrados')).toBeInTheDocument()
    expect(screen.getByRole('button', { name: 'Crear cuenta' })).toBeInTheDocument()
  })

  it('sin línea de contexto ni acciones solo queda el título', () => {
    const { container } = render(<AdminPageHeader title="Obras" />)
    expect(container.querySelector('header')!.children).toHaveLength(1)
    expect(container.querySelector('p')).toBeNull()
  })
})

describe('FiltroSegmentado', () => {
  const opciones = [
    { valor: 'a', etiqueta: 'Pendientes', cuenta: 3 },
    { valor: 'b', etiqueta: 'Pagadas' },
  ] as const

  it('es un grupo con nombre; la opción elegida va marcada y lleva su contador', () => {
    render(<FiltroSegmentado etiqueta="Estado" opciones={opciones} valor="a" onChange={() => {}} />)
    expect(screen.getByRole('group', { name: 'Estado' })).toBeInTheDocument()
    expect(screen.getByRole('button', { name: /^Pendientes\s*3$/ })).toHaveAttribute('aria-pressed', 'true')
    expect(screen.getByRole('button', { name: 'Pagadas' })).toHaveAttribute('aria-pressed', 'false')
  })

  it('al elegir otra opción avisa con su valor; el contador de una opción no elegida va en gris', () => {
    const onChange = vi.fn()
    render(<FiltroSegmentado etiqueta="Estado" opciones={opciones} valor="b" onChange={onChange} />)
    expect(screen.getByText('3')).toHaveClass('bg-bg-subtle')
    fireEvent.click(screen.getByRole('button', { name: /^Pendientes\s*3$/ }))
    expect(onChange).toHaveBeenCalledWith('a')
  })
})
