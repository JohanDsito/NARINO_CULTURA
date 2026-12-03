import { describe, expect, it } from 'vitest'
import { render, screen, within } from '@testing-library/react'

import type { Event, OrganizerContact } from '@/api/events.api'
import { OrganizerContactBlock } from '@/components/events/organizer-contact'

const VACIO: OrganizerContact = {
  website_url: '',
  instagram_url: '',
  facebook_url: '',
  tiktok_url: '',
  youtube_url: '',
  phone: '',
}

function organizador(contact?: OrganizerContact | null): Event['organizer'] {
  return { id: 'g1', first_name: 'Lucía', last_name: 'Paz', contact } as Event['organizer']
}

describe('OrganizerContactBlock (#512)', () => {
  it('sin contacto publicado solo dice quién organiza', () => {
    const { rerender } = render(<OrganizerContactBlock organizer={organizador(null)} />)
    expect(screen.getByText('Organiza:')).toBeInTheDocument()
    expect(screen.getByText('Lucía Paz')).toBeInTheDocument()
    expect(screen.queryByRole('list')).not.toBeInTheDocument()

    rerender(<OrganizerContactBlock organizer={organizador()} />)
    expect(screen.queryByRole('list')).not.toBeInTheDocument()
  })

  it('muestra los enlaces que publicó, en una pestaña nueva, y el teléfono para llamar', () => {
    render(
      <OrganizerContactBlock
        organizer={organizador({
          ...VACIO,
          website_url: 'https://lucia.co',
          instagram_url: 'https://instagram.com/lucia',
          facebook_url: 'https://facebook.com/lucia',
          tiktok_url: 'https://www.tiktok.com/@lucia',
          youtube_url: 'https://www.youtube.com/@lucia',
          phone: '+57 300 123-4567',
        })}
      />,
    )
    const lista = within(screen.getByRole('list', { name: 'Contacto de Lucía Paz' }))
    expect(lista.getByRole('link', { name: 'Sitio web' })).toHaveAttribute('href', 'https://lucia.co')
    expect(lista.getByRole('link', { name: 'Instagram' })).toHaveAttribute('target', '_blank')
    expect(lista.getByRole('link', { name: 'Instagram' })).toHaveAttribute('rel', 'noopener noreferrer')
    expect(lista.getByRole('link', { name: 'Facebook' })).toBeInTheDocument()
    expect(lista.getByRole('link', { name: 'TikTok' })).toBeInTheDocument()
    expect(lista.getByRole('link', { name: 'YouTube' })).toBeInTheDocument()
    expect(lista.getByRole('link', { name: '+57 300 123-4567' })).toHaveAttribute('href', 'tel:+573001234567')
  })

  it('no pone en la página un enlace que no sea http(s); con solo el teléfono muestra el teléfono', () => {
    render(
      <OrganizerContactBlock
        organizer={organizador({ ...VACIO, instagram_url: 'javascript:alert(1)', phone: '3001234567' })}
      />,
    )
    expect(screen.queryByRole('link', { name: 'Instagram' })).not.toBeInTheDocument()
    expect(screen.getByRole('link', { name: '3001234567' })).toBeInTheDocument()
  })

  it('con solo enlaces no muestra teléfono', () => {
    render(<OrganizerContactBlock organizer={organizador({ ...VACIO, youtube_url: 'https://youtube.com/@x' })} />)
    expect(screen.getAllByRole('link')).toHaveLength(1)
  })
})
