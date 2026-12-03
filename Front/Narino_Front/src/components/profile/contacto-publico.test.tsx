import { describe, expect, it } from 'vitest'
import { render, screen } from '@testing-library/react'

import { enlacesDeContacto } from '@/components/profile/enlaces-de-contacto'
import { TelefonoPublico } from '@/components/profile/telefono-publico'
import type { ContactoPublico } from '@/types'

const VACIO: ContactoPublico = { website_url: '', instagram_url: '', facebook_url: '', tiktok_url: '', youtube_url: '', phone: '' }

describe('Contacto público (V-0035)', () => {
  it('sin contacto, que es cuando no encendió el interruptor, no hay enlaces ni teléfono', () => {
    expect(enlacesDeContacto(null, 'x')).toEqual([])
    expect(enlacesDeContacto(undefined, 'x')).toEqual([])
    expect(enlacesDeContacto(VACIO, 'x')).toEqual([])
    const { container } = render(<TelefonoPublico contacto={null} hover="x" />)
    expect(container).toBeEmptyDOMElement()
    render(<TelefonoPublico contacto={VACIO} hover="x" />)
    expect(container).toBeEmptyDOMElement()
  })

  it('cada enlace publicado con su red, en orden, y el sitio web con el color de la página', () => {
    const todos = enlacesDeContacto(
      {
        website_url: 'https://web.co',
        instagram_url: 'https://www.instagram.com/x',
        facebook_url: 'https://www.facebook.com/x',
        tiktok_url: 'https://www.tiktok.com/@x',
        youtube_url: 'https://www.youtube.com/@x',
        phone: '',
      },
      'hover:text-magenta',
    )
    expect(todos.map((e) => [e.label, e.href])).toEqual([
      ['Instagram', 'https://www.instagram.com/x'],
      ['Facebook', 'https://www.facebook.com/x'],
      ['TikTok', 'https://www.tiktok.com/@x'],
      ['YouTube', 'https://www.youtube.com/@x'],
      ['Sitio web', 'https://web.co'],
    ])
    expect(todos[4].hover).toBe('hover:text-magenta')
  })

  it('el teléfono enlaza con tel: solo con dígitos y el +', () => {
    render(<TelefonoPublico contacto={{ ...VACIO, phone: '+57 (300) 123-4567' }} hover="hover:text-azul" />)
    expect(screen.getByRole('link', { name: /\+57 \(300\) 123-4567/ })).toHaveAttribute('href', 'tel:+573001234567')
  })
})
