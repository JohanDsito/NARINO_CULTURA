import { describe, it, expect } from 'vitest'
import { screen } from '@testing-library/react'

import { ObraMusicalCard } from '@/components/musician/obra-musical-card'
import { makeObraMusical } from '@/test/fixtures'
import { renderWithProviders } from '@/test/render'

describe('ObraMusicalCard', () => {
  it('con video de YouTube lo incrusta, y muestra título, tipo, músico y fecha de llegada', () => {
    const { container } = renderWithProviders(
      <ObraMusicalCard
        obra={makeObraMusical({
          work_type: 'LIVE',
          youtube_url: 'https://www.youtube.com/watch?v=abc123def45',
          audio_file: 'https://cdn.test/a.mp3',
          spotify_track_url: 'https://open.spotify.com/track/x',
        })}
      />,
    )
    expect(screen.getByTitle('Guaneña')).toHaveAttribute('src', 'https://www.youtube-nocookie.com/embed/abc123def45')
    expect(screen.getByRole('heading', { name: 'Guaneña' })).toBeInTheDocument()
    expect(screen.getByText('En vivo')).toBeInTheDocument()
    expect(screen.getByRole('link', { name: 'Banda del Galeras' })).toHaveAttribute('href', '/musicians/banda-del-galeras')
    expect(screen.getByText('Publicada el 6 de diciembre de 2026')).toBeInTheDocument()
    // Con video no se repiten el audio ni los enlaces
    expect(container.querySelector('audio')).toBeNull()
    expect(screen.queryByRole('link', { name: 'Spotify' })).not.toBeInTheDocument()
  })

  it('sin video: la portada de la obra y el audio para escucharla', () => {
    const { container } = renderWithProviders(
      <ObraMusicalCard
        obra={makeObraMusical({ thumbnail: 'https://img.test/portada.jpg', musician_image_url: 'https://img.test/m.jpg', audio_file: 'https://cdn.test/a.mp3' })}
      />,
    )
    expect(container.querySelector('img')).toHaveAttribute('src', 'https://img.test/portada.jpg')
    expect(screen.getByLabelText('Escuchar Guaneña')).toHaveAttribute('src', 'https://cdn.test/a.mp3')
  })

  it('sin portada usa la foto del músico, y sin audio ofrece los enlaces de Spotify y SoundCloud', () => {
    const { container } = renderWithProviders(
      <ObraMusicalCard
        obra={makeObraMusical({
          musician_image_url: 'https://img.test/m.jpg',
          spotify_track_url: 'https://open.spotify.com/track/x',
          soundcloud_embed: 'https://soundcloud.com/banda/guanena',
        })}
      />,
    )
    expect(container.querySelector('img')).toHaveAttribute('src', 'https://img.test/m.jpg')
    expect(screen.getByRole('link', { name: 'Spotify' })).toHaveAttribute('href', 'https://open.spotify.com/track/x')
    expect(screen.getByRole('link', { name: 'SoundCloud' })).toHaveAttribute('href', 'https://soundcloud.com/banda/guanena')
  })

  it('sin imagen ni enlaces: el recuadro de música; un SoundCloud que no es enlace no se ofrece y un tipo desconocido se muestra tal cual', () => {
    const { container } = renderWithProviders(
      <ObraMusicalCard obra={makeObraMusical({ soundcloud_embed: '<iframe></iframe>', work_type: 'OTRO' as never })} />,
    )
    expect(container.querySelector('img')).toBeNull()
    expect(container.querySelector('.bg-azul-tint svg')).not.toBeNull()
    expect(screen.queryByRole('link', { name: 'SoundCloud' })).not.toBeInTheDocument()
    expect(screen.getByText('OTRO')).toBeInTheDocument()
  })
})
