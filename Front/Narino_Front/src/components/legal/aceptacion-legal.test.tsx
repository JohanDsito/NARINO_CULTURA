import { act, fireEvent, screen, waitFor } from '@testing-library/react'
import { beforeEach, describe, expect, it, vi } from 'vitest'

import { renderWithProviders } from '@/test/render'
import { useAuthStore } from '@/store/authStore'
import { useLegalStore } from '@/store/legalStore'
import type { User } from '@/types'

const aceptarLegal = vi.hoisted(() => vi.fn())
vi.mock('@/api/legal.api', () => ({ aceptarLegal }))
const toast = vi.hoisted(() => ({ success: vi.fn(), error: vi.fn() }))
vi.mock('sonner', () => ({ toast }))

import { ACEPTADOS, AceptacionLegal, TITULO_ACEPTACION } from './aceptacion-legal'

const PRIVACIDAD = /Autorizo el tratamiento de mis datos/
const TERMINOS = /Acepto los Términos y condiciones/

function cuenta(extra: Partial<User> = {}): User {
  return {
    id: 'u1', email: 'carmen@test.com', first_name: 'Carmen', last_name: 'Rosero', role: 'buyer', is_verified: true,
    legal_pending: true, ...extra,
  }
}

function entrar(user: User | null = cuenta()) {
  useAuthStore.setState({ user, isAuthenticated: user !== null, accessToken: user ? 'a' : null })
}

function abrir() {
  return renderWithProviders(<AceptacionLegal />)
}

function marcarAmbas() {
  fireEvent.click(screen.getByRole('checkbox', { name: PRIVACIDAD }))
  fireEvent.click(screen.getByRole('checkbox', { name: TERMINOS }))
}

describe('«Actualizamos los términos y la política» (V-0037, G)', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    useLegalStore.setState({ pedida: false, cerradaPor: null })
    entrar()
  })

  it('aparece al entrar con una cuenta que debe aceptar, con los dos enlaces en otra pestaña', () => {
    abrir()
    expect(screen.getByRole('alertdialog', { name: TITULO_ACEPTACION })).toBeInTheDocument()
    expect(screen.getByRole('link', { name: /Política de privacidad/ })).toHaveAttribute('href', '/privacidad')
    expect(screen.getByRole('link', { name: /Términos y condiciones/ })).toHaveAttribute('href', '/terminos')
    expect(screen.getByRole('link', { name: /Términos y condiciones/ })).toHaveAttribute('target', '_blank')
  })

  it('no aparece si la cuenta está al día, ni sin sesión', () => {
    entrar(cuenta({ legal_pending: false }))
    const { unmount } = abrir()
    expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument()
    unmount()
    entrar(null)
    useLegalStore.setState({ pedida: true })
    abrir()
    expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument()
  })

  it('«Ahora no» deja seguir; vuelve cuando una acción la pide, y para otra cuenta aparece sola', () => {
    abrir()
    fireEvent.click(screen.getByRole('button', { name: 'Ahora no' }))
    expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument()
    expect(aceptarLegal).not.toHaveBeenCalled()
    act(() => useLegalStore.getState().pedir())
    expect(screen.getByRole('alertdialog', { name: TITULO_ACEPTACION })).toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: 'Ahora no' }))
    expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument()
    act(() => entrar(cuenta({ id: 'u2' })))
    expect(screen.getByRole('alertdialog', { name: TITULO_ACEPTACION })).toBeInTheDocument()
  })

  it('una cuenta al día también la ve si una acción la pide (la versión cambió después de entrar)', () => {
    entrar(cuenta({ legal_pending: false }))
    abrir()
    act(() => useLegalStore.getState().pedir())
    expect(screen.getByRole('alertdialog', { name: TITULO_ACEPTACION })).toBeInTheDocument()
  })

  it('sin las dos casillas dice cuál falta y no envía nada', async () => {
    abrir()
    fireEvent.click(screen.getByRole('button', { name: 'Aceptar y continuar' }))
    expect(await screen.findByText('Marca la casilla de la Política de privacidad para continuar.')).toBeInTheDocument()
    expect(screen.getByText('Marca la casilla de los Términos y condiciones para continuar.')).toBeInTheDocument()
    fireEvent.click(screen.getByRole('checkbox', { name: PRIVACIDAD }))
    fireEvent.click(screen.getByRole('button', { name: 'Aceptar y continuar' }))
    await waitFor(() =>
      expect(screen.queryByText('Marca la casilla de la Política de privacidad para continuar.')).not.toBeInTheDocument(),
    )
    expect(screen.getByText('Marca la casilla de los Términos y condiciones para continuar.')).toBeInTheDocument()
    expect(aceptarLegal).not.toHaveBeenCalled()
  })

  it('con las dos acepta una sola vez aunque toquen dos veces, deja la cuenta al día y se cierra', async () => {
    let responder: (u: User) => void = () => {}
    aceptarLegal.mockReturnValueOnce(new Promise<User>((r) => { responder = r }))
    abrir()
    marcarAmbas()
    const boton = screen.getByRole('button', { name: 'Aceptar y continuar' })
    fireEvent.click(boton)
    fireEvent.click(boton)
    await waitFor(() => expect(aceptarLegal).toHaveBeenCalledTimes(1))
    expect(await screen.findByRole('button', { name: 'Guardando…' })).toBeDisabled()
    expect(screen.getByRole('button', { name: 'Ahora no' })).toBeDisabled()
    await act(async () => responder(cuenta({ legal_pending: false, terms_version: '1.0' })))
    await waitFor(() => expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument())
    expect(aceptarLegal).toHaveBeenCalledTimes(1)
    expect(useAuthStore.getState().user).toEqual(expect.objectContaining({ legal_pending: false, terms_version: '1.0' }))
    expect(toast.success).toHaveBeenCalledWith(ACEPTADOS)
  })

  it('si falla muestra el error del servidor y sigue abierta para intentar de nuevo', async () => {
    aceptarLegal.mockRejectedValueOnce({ isAxiosError: true, response: { status: 500, data: { detail: 'Intenta más tarde.' } } })
    aceptarLegal.mockResolvedValueOnce(cuenta({ legal_pending: false }))
    abrir()
    marcarAmbas()
    fireEvent.click(screen.getByRole('button', { name: 'Aceptar y continuar' }))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('Intenta más tarde.'))
    expect(screen.getByRole('alertdialog', { name: TITULO_ACEPTACION })).toBeInTheDocument()
    fireEvent.click(await screen.findByRole('button', { name: 'Aceptar y continuar' }))
    await waitFor(() => expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument())
    expect(aceptarLegal).toHaveBeenCalledTimes(2)
  })
})
