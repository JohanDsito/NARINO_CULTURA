import type { ReactElement } from 'react'

import { beforeEach, describe, expect, it, vi } from 'vitest'
import { fireEvent, screen } from '@testing-library/react'

import { getArtworkCategories } from '@/api/artworks.api'
import { getMusicGenres } from '@/api/musicians.api'
import { CreateAccountForm } from '@/components/admin/create-account-form'
import { ArtistProfileForm } from '@/components/artist/artist-profile-form'
import { RegisterForm } from '@/components/auth/register-form'
import { MusicalWorkEditor } from '@/components/musician/musical-work-editor'
import { EMPTY_WORK_FORM } from '@/components/musician/musical-work-form'
import { MusicianProfileForm } from '@/components/musician/musician-profile-form'
import { LARGO } from '@/constants/limites'
import ArtworkCreatePage from '@/pages/artist/ArtworkCreatePage'
import ArtistEventCreatePage from '@/pages/events/ArtistEventCreatePage'
import UserProfilePage from '@/pages/user/UserProfilePage'
import { useAuthStore } from '@/store/authStore'
import { renderWithProviders } from '@/test/render'
import type { User } from '@/types'

vi.mock('@/api/artworks.api', () => ({ createArtwork: vi.fn(), getArtworkCategories: vi.fn() }))
vi.mock('@/api/musicians.api', () => ({
  createMusicianProfile: vi.fn(),
  updateMusicianProfile: vi.fn(),
  getMusicGenres: vi.fn(),
}))
vi.mock('@/api/artists.api', () => ({ createArtistProfile: vi.fn(), updateArtistProfile: vi.fn() }))
vi.mock('@/api/events.api', () => ({ eventsApi: { createArtistEvent: vi.fn(), getEventById: vi.fn(), updateEvent: vi.fn() } }))
vi.mock('@/api/auth.api', () => ({
  register: vi.fn(),
  resendVerification: vi.fn(),
  updateMe: vi.fn(),
  uploadAvatar: vi.fn(),
  deleteAccount: vi.fn(),
  changePassword: vi.fn(),
}))
vi.mock('sonner', () => ({ toast: { error: vi.fn(), success: vi.fn(), info: vi.fn() } }))

const USER = { id: 'u1', email: 'ana@test.co', first_name: 'Ana', last_name: 'Paz', role: 'artist' } as User

// Cada campo con su límite de la tabla común (la app usa la misma, ver limites.test.ts). `maxLength` corta lo que se
// escribe, igual que `maxLength` en Flutter.
const FORMULARIOS: [string, () => ReactElement, [string, keyof typeof LARGO][], (() => void)?][] = [
  [
    'Publicar obra',
    () => <ArtworkCreatePage />,
    [
      ['title', 'tituloObra'],
      ['description', 'descripcionObra'],
      ['technique', 'tecnica'],
      ['dimensions', 'dimensiones'],
      ['material', 'material'],
    ],
  ],
  [
    'Publicar evento',
    () => <ArtistEventCreatePage />,
    [
      ['title', 'nombreEvento'],
      ['location', 'lugarEvento'],
      ['description', 'descripcionEvento'],
      ['ticket_url', 'enlaceEntradas'],
    ],
  ],
  [
    'Registro de artista',
    () => <RegisterForm />,
    [
      ['firstName', 'nombres'],
      ['lastName', 'apellidos'],
      ['email', 'correo'],
      ['phone', 'telefono'],
      ['artisticName', 'nombreArtistico'],
      ['discipline', 'disciplina'],
      ['city', 'municipio'],
    ],
    () => fireEvent.change(document.getElementById('role')!, { target: { value: 'artist' } }),
  ],
  [
    'Mi perfil',
    () => <UserProfilePage />,
    [
      ['first_name', 'nombres'],
      ['last_name', 'apellidos'],
      ['phone', 'telefono'],
    ],
  ],
  [
    'Crear cuenta (administración)',
    () => <CreateAccountForm pending={false} serverErrors={{}} onSubmit={vi.fn()} onCancel={vi.fn()} />,
    [
      ['new-first-name', 'nombres'],
      ['new-last-name', 'apellidos'],
      ['new-email', 'correo'],
      ['new-phone', 'telefono'],
    ],
  ],
  [
    'Perfil de artista',
    () => <ArtistProfileForm profile={null} user={USER} />,
    [
      ['artisticName', 'nombreArtistico'],
      ['city', 'municipio'],
      ['discipline', 'disciplina'],
      ['bio', 'biografia'],
      ['contactPhone', 'telefono'],
    ],
  ],
  [
    'Perfil de músico',
    () => <MusicianProfileForm profile={null} user={USER} />,
    [
      ['artisticName', 'nombreArtistico'],
      ['city', 'municipio'],
      ['region', 'region'],
      ['bio', 'biografia'],
    ],
  ],
  [
    'Obra musical',
    () => (
      <MusicalWorkEditor
        heading="Nueva obra"
        cardTitle="Datos"
        initial={EMPTY_WORK_FORM}
        submitLabel="Guardar"
        isPending={false}
        onSubmit={vi.fn()}
      />
    ),
    [
      ['title', 'tituloObraMusical'],
      ['description', 'descripcionObraMusical'],
    ],
  ],
]

beforeEach(() => {
  vi.clearAllMocks()
  useAuthStore.setState({ user: USER, isAuthenticated: true })
  vi.mocked(getArtworkCategories).mockResolvedValue([])
  vi.mocked(getMusicGenres).mockResolvedValue([])
})

describe('MO-EXP-02: cada formulario de la web corta en el límite común con la app', () => {
  it.each(FORMULARIOS)('%s', async (_nombre, formulario, campos, preparar) => {
    renderWithProviders(formulario())
    await screen.findAllByRole('textbox')
    preparar?.()
    for (const [id, largo] of campos) {
      const campo = document.getElementById(id)
      expect(campo, `#${id}`).not.toBeNull()
      expect(campo, `#${id}`).toHaveAttribute('maxlength', String(LARGO[largo]))
    }
  })
})
