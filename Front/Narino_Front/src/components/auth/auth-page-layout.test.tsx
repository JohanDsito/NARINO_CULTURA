import { describe, it, expect } from 'vitest'
import { render, screen } from '@testing-library/react'

import { AuthPageLayout } from '@/components/auth/auth-page-layout'

describe('AuthPageLayout', () => {
  it('con todo: línea pequeña, título de la página, su texto, la tarjeta con título y texto, el formulario y los enlaces', () => {
    render(
      <AuthPageLayout
        kicker="El alma del Carnaval"
        title="Bienvenida de nuevo"
        subtitle="Entra para seguir"
        cardTitle="Iniciar sesión"
        description="Con tu correo y tu contraseña"
        footer={<a href="/register">Regístrate</a>}
      >
        <form aria-label="formulario" />
      </AuthPageLayout>,
    )
    expect(screen.getByText('El alma del Carnaval')).toBeInTheDocument()
    expect(screen.getByRole('heading', { level: 1, name: 'Bienvenida de nuevo' })).toBeInTheDocument()
    expect(screen.getByText('Entra para seguir')).toBeInTheDocument()
    expect(screen.getByRole('heading', { level: 2, name: 'Iniciar sesión' })).toBeInTheDocument()
    expect(screen.getByText('Con tu correo y tu contraseña')).toBeInTheDocument()
    // Con encabezado en la tarjeta, el formulario se separa de él
    expect(screen.getByRole('form', { name: 'formulario' }).parentElement).toHaveClass('mt-5')
    expect(screen.getByRole('link', { name: 'Regístrate' }).parentElement).toHaveClass('mt-5')
  })

  it('solo con lo obligatorio: sin texto, sin encabezado en la tarjeta (el formulario no se separa) y sin enlaces', () => {
    const { container } = render(
      <AuthPageLayout kicker="Cuenta" title="Verificar correo">
        <p>Revisando…</p>
      </AuthPageLayout>,
    )
    expect(screen.getByRole('heading', { level: 1, name: 'Verificar correo' })).toBeInTheDocument()
    expect(screen.queryByRole('heading', { level: 2 })).not.toBeInTheDocument()
    expect(screen.getByText('Revisando…').parentElement).not.toHaveClass('mt-5')
    expect(screen.queryByRole('link')).not.toBeInTheDocument()
    // Solo la marca, la línea, el título y la tarjeta: ni subtítulo ni bloque de enlaces
    expect(container.querySelectorAll('p')).toHaveLength(2)
  })

  it('solo con la descripción en la tarjeta, el formulario también se separa', () => {
    render(
      <AuthPageLayout kicker="Cuenta" title="Recuperar" description="Te enviamos un enlace">
        <p>campos</p>
      </AuthPageLayout>,
    )
    expect(screen.getByText('campos').parentElement).toHaveClass('mt-5')
  })
})
