import { describe, it, expect, vi } from 'vitest'
import { screen } from '@testing-library/react'

import ForgotPasswordPage from '@/pages/auth/ForgotPasswordPage'
import LoginPage from '@/pages/auth/LoginPage'
import RegisterPage from '@/pages/auth/RegisterPage'
import ResetPasswordPage from '@/pages/auth/ResetPasswordPage'
import NotFoundPage from '@/pages/not-found/NotFoundPage'
import { renderWithProviders } from '@/test/render'

vi.mock('@/components/auth/login-form', () => ({ LoginForm: () => <div>formulario-login</div> }))
vi.mock('@/components/auth/register-form', () => ({ RegisterForm: () => <div>formulario-registro</div> }))
vi.mock('@/components/auth/forgot-password-form', () => ({ ForgotPasswordForm: () => <div>formulario-olvido</div> }))
vi.mock('@/components/auth/reset-password-form', () => ({
  ResetPasswordForm: ({ codigoDelEnlace }: { codigoDelEnlace?: string }) => (
    <div>formulario-reset:{String(codigoDelEnlace)}</div>
  ),
}))

describe('Páginas de autenticación', () => {
  it('login: igual al de la app, con el formulario, el registro y la prueba piloto', () => {
    renderWithProviders(<LoginPage />)
    // Como en la app (5-dic): la línea en oro, el título grande (h1) y la tarjeta «Iniciar sesión» (h2)
    expect(screen.getByText('El alma del Carnaval')).toBeInTheDocument()
    expect(screen.getByRole('heading', { level: 1 })).toHaveTextContent('Hola de nuevo')
    expect(screen.getByRole('heading', { level: 2 })).toHaveTextContent('Iniciar sesión')
    expect(screen.getByText('Entra para descubrir, comprar y vibrar con la cultura de Nariño.')).toBeInTheDocument()
    expect(screen.getByText('formulario-login')).toBeInTheDocument()
    // RNF09 (c): el nombre accesible es el texto visible (WCAG 2.5.3)
    expect(screen.getByRole('link', { name: 'Regístrate' })).toHaveAttribute('href', '/register')
    expect(screen.getByRole('button', { name: 'Vengo a la prueba piloto' })).toBeInTheDocument()
  })

  it('registro: el mismo esqueleto, con el enlace a iniciar sesión', () => {
    renderWithProviders(<RegisterPage />)
    expect(screen.getByRole('heading', { level: 1 })).toHaveTextContent('Crea tu cuenta')
    expect(screen.getByText('Únete a la fiesta')).toBeInTheDocument()
    expect(screen.getByText('formulario-registro')).toBeInTheDocument()
    expect(screen.getByRole('link', { name: 'Iniciar sesión' })).toHaveAttribute('href', '/login')
  })

  it('olvidé mi contraseña: el título grande, la tarjeta con su título y el enlace para volver', () => {
    renderWithProviders(<ForgotPasswordPage />)
    expect(screen.getByRole('heading', { level: 1 })).toHaveTextContent('¿Olvidaste tu contraseña?')
    expect(screen.getByRole('heading', { level: 2 })).toHaveTextContent('Recuperar contraseña')
    expect(screen.getByText('Escribe el correo de tu cuenta y te enviaremos el enlace.')).toBeInTheDocument()
    expect(screen.getByText('formulario-olvido')).toBeInTheDocument()
    expect(screen.getByRole('link', { name: 'Volver a iniciar sesión' })).toHaveAttribute('href', '/login')
  })

  it('restablecer con el enlace del correo: guarda el código, lo quita de la dirección y pide solo la contraseña', () => {
    renderWithProviders(<ResetPasswordPage />, { route: '/reset-password?token=abc123' })
    expect(screen.getByRole('heading', { level: 1, name: 'Define tu nueva contraseña' })).toBeInTheDocument()
    expect(screen.getByText('formulario-reset:abc123')).toBeInTheDocument()
    // La dirección queda sin el código, y el formulario lo conserva
    expect(screen.getByTestId('location')).toHaveTextContent(/^\/reset-password$/)
    expect(screen.getAllByRole('heading', { level: 1 })).toHaveLength(1)
    expect(screen.getByRole('link', { name: 'Volver a iniciar sesión' })).toHaveAttribute('href', '/login')
  })

  it('restablecer sin enlace: la persona escribe el código del correo', () => {
    renderWithProviders(<ResetPasswordPage />, { route: '/reset-password' })
    expect(screen.getByRole('heading', { level: 1, name: 'Restablecer contraseña' })).toBeInTheDocument()
    expect(screen.getByText('Escribe el código que te llegó al correo y define tu nueva contraseña.')).toBeInTheDocument()
    expect(screen.getByText('formulario-reset:undefined')).toBeInTheDocument()
  })

  it('ninguna de las dos formas dice «token»', () => {
    for (const route of ['/reset-password?token=abc123', '/reset-password']) {
      const { unmount } = renderWithProviders(<ResetPasswordPage />, { route })
      expect(document.body.textContent).not.toMatch(/token/i)
      unmount()
    }
  })

  it('no encontrada: ofrece ir al inicio o iniciar sesión', () => {
    renderWithProviders(<NotFoundPage />)
    expect(screen.getByText('La ruta que intentas abrir no existe o fue movida.')).toBeInTheDocument()
    expect(screen.getByRole('link', { name: 'Ir al inicio' })).toHaveAttribute('href', '/')
    expect(screen.getByRole('link', { name: 'Ir a login' })).toHaveAttribute('href', '/login')
  })
})
