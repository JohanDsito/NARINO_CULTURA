import { beforeEach, describe, expect, it, vi } from 'vitest'
import { fireEvent, screen, waitFor } from '@testing-library/react'
import { AxiosError, type AxiosResponse } from 'axios'
import { toast } from 'sonner'

import { updateMe } from '@/api/auth.api'
import { ContactSection } from '@/components/profile/contact-section'
import { useAuthStore } from '@/store/authStore'
import { renderWithProviders } from '@/test/render'
import type { User } from '@/types'

vi.mock('@/api/auth.api', () => ({ updateMe: vi.fn() }))
vi.mock('sonner', () => ({ toast: { error: vi.fn(), success: vi.fn() } }))

const actualizar = vi.mocked(updateMe)
const AYUDA_PUBLICA =
  'Encendido, se ven junto a los eventos que organizas, con tu teléfono si lo diste. Apagado, nadie los ve.'

function cuenta(role: User['role'], extra: Partial<User> = {}): User {
  return { id: 'u1', email: 'lucia@test.com', first_name: 'Lucía', last_name: 'Paz', role, is_verified: true, ...extra }
}

const escribir = (label: string, value: string) => fireEvent.change(screen.getByLabelText(label), { target: { value } })
const guardar = () => fireEvent.click(screen.getByRole('button', { name: 'Guardar contacto y redes' }))

function error400(data: unknown) {
  return new AxiosError('x', 'ERR', undefined, undefined, { status: 400, data } as AxiosResponse)
}

describe('ContactSection (#512)', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    useAuthStore.setState({ user: null, isAuthenticated: true })
  })

  it('comprador: edita sus redes pero no tiene interruptor, porque nunca se publica', async () => {
    const user = cuenta('buyer')
    useAuthStore.setState({ user })
    actualizar.mockResolvedValue({ ...user, instagram_url: 'https://instagram.com/lucia' })
    renderWithProviders(<ContactSection user={user} />)

    expect(screen.getByRole('heading', { name: 'Contacto y redes' })).toBeInTheDocument()
    expect(screen.getByText('Pega el enlace o escribe tu @usuario.')).toBeInTheDocument()
    expect(screen.getByText('Se guardan en tu cuenta y no se publican en ninguna página.')).toBeInTheDocument()
    expect(screen.queryByRole('switch')).not.toBeInTheDocument()
    expect(screen.getByLabelText('Instagram')).toHaveAttribute('maxLength', '200')

    escribir('Instagram', '@lucia')
    guardar()
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Contacto y redes guardados.'))
    expect(actualizar).toHaveBeenCalledWith({
      website_url: '',
      instagram_url: 'https://instagram.com/lucia',
      facebook_url: '',
      tiktok_url: '',
      youtube_url: '',
    })
    expect(useAuthStore.getState().user?.instagram_url).toBe('https://instagram.com/lucia')
    expect(screen.getByLabelText('Instagram')).toHaveValue('https://instagram.com/lucia')
  })

  it('gestor cultural: carga lo guardado y publica con el interruptor, apagado por defecto', async () => {
    const user = cuenta('cultural_manager', { website_url: 'https://lucia.co', facebook_url: null as unknown as string })
    actualizar.mockResolvedValue({ ...user, show_public_contact: true })
    renderWithProviders(<ContactSection user={user} />)

    expect(screen.getByLabelText('Sitio web')).toHaveValue('https://lucia.co')
    expect(screen.getByLabelText('Facebook')).toHaveValue('')
    const interruptor = screen.getByRole('switch', { name: 'Mostrar mi contacto y mis enlaces en público' })
    expect(interruptor).not.toBeChecked()
    expect(interruptor).toHaveAccessibleDescription(AYUDA_PUBLICA)
    fireEvent.click(interruptor)
    guardar()
    await waitFor(() => expect(actualizar).toHaveBeenCalledWith(expect.objectContaining({ show_public_contact: true })))
  })

  it('artista con el interruptor encendido lo ve encendido', () => {
    renderWithProviders(<ContactSection user={cuenta('artist', { show_public_contact: true })} />)
    expect(screen.getByRole('switch')).toBeChecked()
  })

  it('un enlace mal escrito se marca en su campo y no se envía; al corregirlo se guarda', async () => {
    const user = cuenta('cultural_manager')
    actualizar.mockResolvedValue(user)
    renderWithProviders(<ContactSection user={user} />)
    escribir('TikTok', 'no es un enlace')
    guardar()
    expect(await screen.findByText('Revisa el enlace')).toBeInTheDocument()
    expect(screen.getByLabelText('TikTok')).toHaveAttribute('aria-invalid', 'true')
    expect(screen.getByLabelText('TikTok')).toHaveAccessibleDescription('Revisa el enlace')
    expect(screen.getByLabelText('YouTube')).not.toHaveAttribute('aria-invalid')
    expect(actualizar).not.toHaveBeenCalled()

    escribir('TikTok', '@lucia')
    guardar()
    await waitFor(() => expect(actualizar).toHaveBeenCalled())
    expect(screen.queryByText('Revisa el enlace')).not.toBeInTheDocument()
  })

  it('los errores del servidor por campo se muestran en su campo', async () => {
    actualizar.mockRejectedValue(error400({ youtube_url: ['Introduzca una URL válida.'], phone: ['otro'] }))
    renderWithProviders(<ContactSection user={cuenta('buyer')} />)
    guardar()
    expect(await screen.findByText('Introduzca una URL válida.')).toBeInTheDocument()
    expect(screen.getByLabelText('YouTube')).toHaveAttribute('aria-invalid', 'true')
    expect(toast.error).not.toHaveBeenCalled()
  })

  it('otro error se avisa con un mensaje', async () => {
    actualizar.mockRejectedValue(error400({ detail: 'No se pudo guardar.' }))
    renderWithProviders(<ContactSection user={cuenta('buyer')} />)
    guardar()
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('No se pudo guardar.'))
  })

  it('mientras guarda, el botón dice «Guardando…» y no se puede volver a enviar', async () => {
    actualizar.mockReturnValue(new Promise(() => {}))
    renderWithProviders(<ContactSection user={cuenta('buyer')} />)
    guardar()
    expect(await screen.findByRole('button', { name: 'Guardando…' })).toBeDisabled()
  })
})
