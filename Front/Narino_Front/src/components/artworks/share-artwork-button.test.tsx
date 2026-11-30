import { describe, it, expect, beforeEach, afterEach, vi } from 'vitest'
import { fireEvent, render, screen, waitFor } from '@testing-library/react'
import { toast } from 'sonner'

import { ShareArtworkButton } from '@/components/artworks/share-artwork-button'

vi.mock('@/config/env', () => ({ API_BASE_URL: 'https://api.test' }))
vi.mock('sonner', () => ({ toast: { success: vi.fn(), error: vi.fn() } }))

// La URL de compartir es la del backend (la misma de la app), no `window.location.origin`
const URL_OBRA = 'https://api.test/compartir/obras/art-1/'
const TEXTO = `🎨 Volcán Galeras — por Ana Barniz\n\nDescubre esta obra en Nariño Cultura:\n${URL_OBRA}`

function setNavigator(share: unknown, writeText: unknown) {
  Object.defineProperty(navigator, 'share', { value: share, configurable: true })
  Object.defineProperty(navigator, 'clipboard', { value: { writeText }, configurable: true })
}

function renderButton(artistName?: string) {
  return render(<ShareArtworkButton artworkId="art-1" title="Volcán Galeras" artistName={artistName} />)
}

describe('ShareArtworkButton', () => {
  beforeEach(() => {
    vi.clearAllMocks()
  })
  afterEach(() => {
    Reflect.deleteProperty(navigator, 'share')
    Reflect.deleteProperty(navigator, 'clipboard')
  })

  it('con navigator.share abre el menú nativo con el texto de la app y no muestra el menú propio', async () => {
    const share = vi.fn().mockResolvedValue(undefined)
    setNavigator(share, vi.fn())
    renderButton('Ana Barniz')
    fireEvent.click(screen.getByRole('button', { name: 'Compartir' }))
    await waitFor(() => expect(share).toHaveBeenCalledWith({ title: 'Volcán Galeras', text: TEXTO }))
    expect(screen.queryByRole('group')).not.toBeInTheDocument()
  })

  it('si el usuario cierra la hoja nativa (AbortError) no abre el menú de respaldo', async () => {
    const share = vi.fn().mockRejectedValue(new DOMException('cancelado', 'AbortError'))
    setNavigator(share, vi.fn())
    renderButton('Ana Barniz')
    fireEvent.click(screen.getByRole('button', { name: 'Compartir' }))
    await waitFor(() => expect(share).toHaveBeenCalled())
    expect(screen.queryByRole('group')).not.toBeInTheDocument()
  })

  it.each([
    ['un DOMException distinto', new DOMException('no permitido', 'NotAllowedError')],
    ['un error cualquiera', new Error('falló')],
  ])('si navigator.share falla con %s abre el menú de respaldo', async (_nombre, error) => {
    setNavigator(vi.fn().mockRejectedValue(error), vi.fn())
    renderButton('Ana Barniz')
    fireEvent.click(screen.getByRole('button', { name: 'Compartir' }))
    expect(await screen.findByRole('group', { name: 'Compartir obra' })).toBeInTheDocument()
  })

  it('sin navigator.share abre el menú con WhatsApp y Facebook codificados con encodeURIComponent', async () => {
    renderButton('Ana Barniz')
    const trigger = screen.getByRole('button', { name: 'Compartir' })
    fireEvent.click(trigger)
    expect(await screen.findByRole('group')).toBeInTheDocument()
    expect(trigger).toHaveAttribute('aria-expanded', 'true')
    expect(screen.getByRole('link', { name: 'WhatsApp' })).toHaveAttribute(
      'href',
      `https://wa.me/?text=${encodeURIComponent(TEXTO)}`,
    )
    expect(screen.getByRole('link', { name: 'Facebook' })).toHaveAttribute(
      'href',
      `https://www.facebook.com/sharer/sharer.php?u=${encodeURIComponent(URL_OBRA)}`,
    )
    expect(screen.getByRole('link', { name: 'WhatsApp' })).toHaveAttribute('target', '_blank')
  })

  it('sin nombre de artista el texto va sin "por"', async () => {
    renderButton()
    fireEvent.click(screen.getByRole('button', { name: 'Compartir' }))
    const href = (await screen.findByRole('link', { name: 'WhatsApp' })).getAttribute('href')
    expect(href).toBe(
      `https://wa.me/?text=${encodeURIComponent(`🎨 Volcán Galeras\n\nDescubre esta obra en Nariño Cultura:\n${URL_OBRA}`)}`,
    )
  })

  it('un segundo clic cierra el menú, y elegir WhatsApp o Facebook también', async () => {
    renderButton('Ana Barniz')
    const trigger = screen.getByRole('button', { name: 'Compartir' })
    fireEvent.click(trigger)
    await screen.findByRole('group')
    fireEvent.click(trigger)
    await waitFor(() => expect(screen.queryByRole('group')).not.toBeInTheDocument())

    for (const nombre of ['WhatsApp', 'Facebook']) {
      fireEvent.click(trigger)
      const item = await screen.findByRole('link', { name: nombre })
      item.addEventListener('click', (e) => e.preventDefault())
      fireEvent.click(item)
      await waitFor(() => expect(screen.queryByRole('group')).not.toBeInTheDocument())
    }
  })

  it('copiar enlace usa el portapapeles, avisa y cierra el menú', async () => {
    const writeText = vi.fn().mockResolvedValue(undefined)
    setNavigator(undefined, writeText)
    renderButton('Ana Barniz')
    fireEvent.click(screen.getByRole('button', { name: 'Compartir' }))
    fireEvent.click(await screen.findByRole('button', { name: 'Copiar enlace' }))
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Enlace copiado al portapapeles'))
    expect(writeText).toHaveBeenCalledWith(URL_OBRA)
    await waitFor(() => expect(screen.queryByRole('group')).not.toBeInTheDocument())
  })

  it('si el portapapeles falla avisa y deja el menú abierto', async () => {
    setNavigator(undefined, vi.fn().mockRejectedValue(new Error('denegado')))
    renderButton('Ana Barniz')
    fireEvent.click(screen.getByRole('button', { name: 'Compartir' }))
    fireEvent.click(await screen.findByRole('button', { name: 'Copiar enlace' }))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('No se pudo copiar el enlace.'))
    expect(screen.getByRole('group')).toBeInTheDocument()
  })

  it('el botón enlaza con el panel mediante aria-controls', async () => {
    renderButton('Ana Barniz')
    const trigger = screen.getByRole('button', { name: 'Compartir' })
    fireEvent.click(trigger)
    const panel = await screen.findByRole('group', { name: 'Compartir obra' })
    expect(trigger).toHaveAttribute('aria-controls', panel.id)
    expect(trigger).not.toHaveAttribute('aria-haspopup')
  })

  it('Escape cierra el panel y devuelve el foco al botón Compartir', async () => {
    renderButton('Ana Barniz')
    const trigger = screen.getByRole('button', { name: 'Compartir' })
    fireEvent.click(trigger)
    const copy = await screen.findByRole('button', { name: 'Copiar enlace' })
    copy.focus()
    fireEvent.keyDown(document, { key: 'Tab' })
    expect(screen.getByRole('group')).toBeInTheDocument()
    fireEvent.keyDown(document, { key: 'Escape' })
    await waitFor(() => expect(screen.queryByRole('group')).not.toBeInTheDocument())
    expect(trigger).toHaveFocus()
    expect(trigger).toHaveAttribute('aria-expanded', 'false')
  })

  it('un clic fuera cierra el panel y devuelve el foco; un clic dentro no lo cierra', async () => {
    renderButton('Ana Barniz')
    const trigger = screen.getByRole('button', { name: 'Compartir' })
    fireEvent.click(trigger)
    const panel = await screen.findByRole('group')
    fireEvent.mouseDown(panel)
    expect(screen.getByRole('group')).toBeInTheDocument()
    fireEvent.mouseDown(document.body)
    await waitFor(() => expect(screen.queryByRole('group')).not.toBeInTheDocument())
    expect(trigger).toHaveFocus()
  })
})
