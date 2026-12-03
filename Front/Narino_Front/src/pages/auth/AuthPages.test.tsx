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
  it('login: muestra el formulario y los enlaces a registro y recuperación', () => {
    renderWithProviders(<LoginPage />)
    // El título de la tarjeta es el h1 de la página: la bienvenida de la izquierda se oculta en el celular
    expect(screen.getByRole('heading', { level: 1 })).toHaveTextContent('Iniciar sesión')
    expect(screen.getByText('formulario-login')).toBeInTheDocument()
    expect(screen.getByRole('link', { name: 'Crear una aquí' })).toHaveAttribute('href', '/register')
    expect(screen.getByRole('link', { name: '¿Olvidaste tu contraseña?' })).toHaveAttribute('href', '/forgot-password')
    // RNF09 (c): el nombre accesible es el texto visible (WCAG 2.5.3)
    expect(screen.getByRole('link', { name: 'Explorar obras' })).toHaveAttribute('href', '/artworks')
  })

  it('registro: muestra el formulario y el enlace a login', () => {
    renderWithProviders(<RegisterPage />)
    expect(screen.getByText('formulario-registro')).toBeInTheDocument()
    expect(screen.getByRole('link', { name: 'Inicia sesión aquí' })).toHaveAttribute('href', '/login')
    expect(screen.getByRole('link', { name: 'Conocer artistas' })).toHaveAttribute('href', '/artists')
  })

  it('olvidé mi contraseña: la misma tarjeta del login, con un solo título y el enlace para volver', () => {
    renderWithProviders(<ForgotPasswordPage />)
    expect(screen.getByRole('heading', { level: 1 })).toHaveTextContent('Recuperar contraseña')
    expect(screen.getAllByRole('heading', { name: 'Recuperar contraseña' })).toHaveLength(1)
    expect(screen.getByText('Solicita un enlace de recuperación si olvidaste tu contraseña.')).toBeInTheDocument()
    expect(screen.getByText('formulario-olvido')).toBeInTheDocument()
    expect(screen.getByRole('link', { name: 'Volver a iniciar sesión' })).toHaveAttribute('href', '/login')
    expect(screen.getByRole('link', { name: 'Explorar obras' })).toHaveAttribute('href', '/artworks')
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
