import { describe, it, expect, beforeEach, vi } from 'vitest'
import { fireEvent, screen, waitFor } from '@testing-library/react'
import { AxiosError, type AxiosResponse } from 'axios'
import { toast } from 'sonner'

import { resendVerification } from '@/api/auth.api'
import { ResendVerificationButton } from '@/components/auth/resend-verification-button'
import { renderWithProviders } from '@/test/render'

vi.mock('@/api/auth.api', () => ({ resendVerification: vi.fn() }))
vi.mock('sonner', () => ({ toast: { success: vi.fn(), error: vi.fn() } }))

const mockedResend = vi.mocked(resendVerification)

describe('ResendVerificationButton', () => {
  beforeEach(() => vi.clearAllMocks())

  it('pide el enlace para el correo, avisa con el mensaje del servidor y muestra el progreso', async () => {
    let resolve!: (v: { message: string }) => void
    mockedResend.mockReturnValue(new Promise((r) => (resolve = r)))
    renderWithProviders(<ResendVerificationButton email="ana@test.com" />)

    fireEvent.click(screen.getByRole('button', { name: 'Reenviar correo de verificación' }))
    expect(await screen.findByRole('button', { name: 'Enviando…' })).toBeDisabled()
    resolve({ message: 'Enviamos un nuevo enlace.' })

    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Enviamos un nuevo enlace.'))
    expect(mockedResend).toHaveBeenCalledWith('ana@test.com')
  })

  it('si el servidor falla (p. ej. demasiadas solicitudes) muestra su mensaje', async () => {
    mockedResend.mockRejectedValue(
      new AxiosError('x', '429', undefined, undefined, {
        status: 429,
        data: { detail: 'Demasiadas solicitudes.' },
      } as AxiosResponse),
    )
    renderWithProviders(<ResendVerificationButton email="ana@test.com" />)

    fireEvent.click(screen.getByRole('button', { name: 'Reenviar correo de verificación' }))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('Demasiadas solicitudes.'))
  })
})
