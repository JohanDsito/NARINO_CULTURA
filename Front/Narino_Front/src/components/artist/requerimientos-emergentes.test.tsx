import { useState } from 'react'
import { describe, it, expect, vi, beforeEach } from 'vitest'
import { fireEvent, render, screen, waitFor, within } from '@testing-library/react'
import { toast } from 'sonner'

import { setArtistEndorsement } from '@/api/admin.api'
import { updateArtistProfile } from '@/api/artists.api'
import { ArtistContact, ArtistServices, WorkshopMembersList } from '@/components/artist/artist-public-details'
import { ArtistProfileForm } from '@/components/artist/artist-profile-form'
import { EndorsementToggle } from '@/components/artist/endorsement-toggle'
import { MEMBERS_MAX, MembersEditor, type MemberDraft } from '@/components/artist/members-editor'
import { SERVICES_MAX, ServicesEditor } from '@/components/artist/services-editor'
import { renderWithProviders } from '@/test/render'
import { getButton } from '@/test/queries'
import type { ArtistProfile } from '@/types'

vi.mock('@/api/artists.api', () => ({ createArtistProfile: vi.fn(), updateArtistProfile: vi.fn() }))
vi.mock('@/api/admin.api', () => ({ setArtistEndorsement: vi.fn() }))
vi.mock('sonner', () => ({ toast: { error: vi.fn(), success: vi.fn() } }))

beforeEach(() => vi.clearAllMocks())

function Servicios({ inicial = [] as string[] }) {
  const [value, setValue] = useState(inicial)
  return <ServicesEditor value={value} onChange={setValue} />
}

function Miembros({ inicial = [] as MemberDraft[] }) {
  const [value, setValue] = useState(inicial)
  return (
    <>
      <MembersEditor value={value} onChange={setValue} />
      <output data-testid="valor">{JSON.stringify(value)}</output>
    </>
  )
}

describe('ServicesEditor (RF42)', () => {
  it('agrega con el botón o con Enter, recorta, ignora repetidos y quita', () => {
    render(<Servicios />)
    const campo = screen.getByLabelText('Oficios y servicios')
    expect(getButton('Agregar')).toBeDisabled()

    fireEvent.change(campo, { target: { value: '  Talla en madera ' } })
    fireEvent.click(getButton('Agregar'))
    fireEvent.change(campo, { target: { value: 'Costura' } })
    fireEvent.keyDown(campo, { key: 'Enter' })
    fireEvent.change(campo, { target: { value: 'talla en MADERA' } })
    fireEvent.keyDown(campo, { key: 'Enter' })
    fireEvent.keyDown(campo, { key: 'a' })

    const lista = screen.getByRole('list', { name: 'Oficios y servicios agregados' })
    expect(within(lista).getAllByRole('listitem').map((li) => li.textContent)).toEqual(['Talla en madera', 'Costura'])
    expect(campo).toHaveValue('')

    fireEvent.click(screen.getByLabelText('Quitar Talla en madera'))
    expect(within(lista).getAllByRole('listitem').map((li) => li.textContent)).toEqual(['Costura'])
  })

  it('con el máximo se bloquea y Enter con el campo vacío no agrega nada', () => {
    render(<Servicios inicial={Array.from({ length: SERVICES_MAX }, (_, i) => `Oficio ${i}`)} />)
    const campo = screen.getByLabelText('Oficios y servicios')
    expect(campo).toBeDisabled()
    expect(campo).toHaveAttribute('placeholder', `Máximo ${SERVICES_MAX}`)
    fireEvent.keyDown(campo, { key: 'Enter' })
    expect(screen.getAllByRole('listitem')).toHaveLength(SERVICES_MAX)
  })

  it('sin oficios no muestra la lista', () => {
    render(<Servicios />)
    fireEvent.keyDown(screen.getByLabelText('Oficios y servicios'), { key: 'Enter' })
    expect(screen.queryByRole('list')).not.toBeInTheDocument()
  })
})

describe('MembersEditor (RF41)', () => {
  it('agrega, edita y quita colaboradores', () => {
    render(<Miembros />)
    fireEvent.click(getButton('Agregar colaborador'))
    fireEvent.change(screen.getByLabelText('Nombre del colaborador 1'), { target: { value: 'Rosa' } })
    fireEvent.change(screen.getByLabelText('Oficio del colaborador 1'), { target: { value: 'Costurera' } })
    fireEvent.change(screen.getByLabelText('Enlace del perfil del colaborador 1'), { target: { value: 'rosa' } })
    fireEvent.click(getButton('Agregar colaborador'))
    expect(JSON.parse(screen.getByTestId('valor').textContent!)).toEqual([
      { name: 'Rosa', trade: 'Costurera', artist_slug: 'rosa' },
      { name: '', trade: '', artist_slug: '' },
    ])

    fireEvent.click(screen.getByLabelText('Quitar al colaborador 1'))
    expect(JSON.parse(screen.getByTestId('valor').textContent!)).toEqual([{ name: '', trade: '', artist_slug: '' }])
  })

  it('con el máximo no deja agregar más', () => {
    render(<Miembros inicial={Array.from({ length: MEMBERS_MAX }, () => ({ name: 'A', trade: 'B', artist_slug: '' }))} />)
    expect(getButton('Agregar colaborador')).toBeDisabled()
  })
})

describe('ArtistProfileForm: campos de RF41, RF42 y RF44', () => {
  const taller = {
    slug: 'taller',
    artistic_name: 'Taller',
    city: '',
    discipline: '',
    bio: '',
    profile_type: 'TALLER',
    contact_email: 'taller@ejemplo.co',
    contact_phone: '300 123 4567',
    services: ['Carrozas'],
    members: [
      { name: 'Rosa', trade: 'Costurera', artist: { slug: 'rosa', artistic_name: 'Rosa' } },
      { name: 'Luis', trade: 'Maestro', artist: null },
    ],
  } as unknown as ArtistProfile

  it('carga el taller y manda contacto, oficios y colaboradores recortados', async () => {
    vi.mocked(updateArtistProfile).mockResolvedValue(taller)
    renderWithProviders(<ArtistProfileForm profile={taller} user={null} />)
    expect(screen.getByLabelText('Tipo de perfil')).toHaveValue('TALLER')
    expect(screen.getByLabelText('Enlace del perfil del colaborador 1')).toHaveValue('rosa')
    fireEvent.change(screen.getByLabelText('Teléfono de contacto'), { target: { value: ' +57 300 ' } })
    fireEvent.change(screen.getByLabelText('Oficio del colaborador 2'), { target: { value: ' Maestro tallador ' } })

    fireEvent.click(getButton('Guardar perfil'))

    await waitFor(() => expect(updateArtistProfile).toHaveBeenCalled())
    expect(vi.mocked(updateArtistProfile).mock.calls[0][1]).toMatchObject({
      profile_type: 'TALLER',
      contact_email: 'taller@ejemplo.co',
      contact_phone: '+57 300',
      services: ['Carrozas'],
      members: [
        { name: 'Rosa', trade: 'Costurera', artist_slug: 'rosa' },
        { name: 'Luis', trade: 'Maestro tallador', artist_slug: '' },
      ],
    })
  })

  it('un colaborador sin nombre u oficio no se guarda', async () => {
    renderWithProviders(<ArtistProfileForm profile={taller} user={null} />)
    fireEvent.change(screen.getByLabelText('Nombre del colaborador 1'), { target: { value: '  ' } })
    fireEvent.click(getButton('Guardar perfil'))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('Cada colaborador necesita nombre y oficio.'))
    expect(updateArtistProfile).not.toHaveBeenCalled()
  })

  it('al pasar a creador individual oculta los colaboradores y no los manda', async () => {
    vi.mocked(updateArtistProfile).mockResolvedValue(taller)
    renderWithProviders(<ArtistProfileForm profile={taller} user={null} />)
    fireEvent.change(screen.getByLabelText('Tipo de perfil'), { target: { value: 'INDIVIDUAL' } })
    expect(screen.queryByText('Colaboradores del taller')).not.toBeInTheDocument()

    fireEvent.click(getButton('Guardar perfil'))

    await waitFor(() => expect(updateArtistProfile).toHaveBeenCalled())
    const payload = vi.mocked(updateArtistProfile).mock.calls[0][1]
    expect(payload.profile_type).toBe('INDIVIDUAL')
    expect(payload).not.toHaveProperty('members')
  })

  it('al pasar a taller muestra el bloque de colaboradores', () => {
    renderWithProviders(<ArtistProfileForm profile={null} user={null} />)
    expect(screen.queryByText('Colaboradores del taller')).not.toBeInTheDocument()
    fireEvent.change(screen.getByLabelText('Tipo de perfil'), { target: { value: 'TALLER' } })
    expect(screen.getByText('Colaboradores del taller')).toBeInTheDocument()
    fireEvent.change(screen.getByLabelText('Correo de contacto'), { target: { value: 'a@b.co' } })
    expect(screen.getByLabelText('Correo de contacto')).toHaveValue('a@b.co')
  })
})

describe('Detalles públicos del perfil', () => {
  it('contacto con mailto y tel (solo dígitos y +); nada si no hay contacto', () => {
    const { rerender, container } = renderWithProviders(<ArtistContact email="taller@ejemplo.co" phone="+57 (300) 123-4567" />)
    expect(screen.getByRole('link', { name: /taller@ejemplo.co/ })).toHaveAttribute('href', 'mailto:taller@ejemplo.co')
    expect(screen.getByRole('link', { name: /\+57 \(300\)/ })).toHaveAttribute('href', 'tel:+573001234567')

    rerender(<ArtistContact email="" phone="300" />)
    expect(screen.queryByRole('link', { name: /@/ })).not.toBeInTheDocument()
    rerender(<ArtistContact email="a@b.co" phone="" />)
    expect(screen.queryByRole('link', { name: /^300/ })).not.toBeInTheDocument()
    rerender(<ArtistContact email="" phone="" />)
    expect(container).toBeEmptyDOMElement()
  })

  it('oficios como etiquetas; sin oficios no muestra nada', () => {
    const { rerender, container } = render(<ArtistServices services={['Talla', 'Costura']} />)
    expect(within(screen.getByRole('list', { name: 'Oficios y servicios' })).getAllByRole('listitem')).toHaveLength(2)
    rerender(<ArtistServices services={[]} />)
    expect(container).toBeEmptyDOMElement()
  })

  it('colaboradores: el que tiene perfil enlaza a él y el otro solo muestra su nombre', () => {
    const { rerender, container } = renderWithProviders(
      <WorkshopMembersList
        members={[
          { name: 'Rosa', trade: 'Costurera', artist: { slug: 'rosa', artistic_name: 'Rosa' } },
          { name: 'Luis', trade: 'Maestro', artist: null },
        ]}
      />,
    )
    expect(screen.getByRole('heading', { name: 'Colaboradores del taller' })).toBeInTheDocument()
    expect(screen.getByRole('link', { name: 'Rosa' })).toHaveAttribute('href', '/artists/rosa')
    expect(screen.getByText('Luis').tagName).toBe('P')
    expect(screen.getByText('Maestro')).toBeInTheDocument()
    rerender(<WorkshopMembersList members={[]} />)
    expect(container).toBeEmptyDOMElement()
  })
})

describe('EndorsementToggle (RF43)', () => {
  it('marca el respaldo y avisa; después lo quita', async () => {
    vi.mocked(setArtistEndorsement).mockResolvedValueOnce({ slug: 'ana', is_endorsed: true, endorsed_at: '2026-11-30' })
    const { unmount } = renderWithProviders(<EndorsementToggle slug="ana" endorsed={false} />)
    fireEvent.click(getButton('Marcar respaldo'))
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Respaldo de Corpocarnaval: marcado.'))
    expect(setArtistEndorsement).toHaveBeenCalledWith('ana', true)
    unmount()

    vi.mocked(setArtistEndorsement).mockResolvedValueOnce({ slug: 'ana', is_endorsed: false, endorsed_at: null })
    renderWithProviders(<EndorsementToggle slug="ana" endorsed />)
    fireEvent.click(getButton('Quitar respaldo'))
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Respaldo de Corpocarnaval: quitado.'))
    expect(vi.mocked(setArtistEndorsement).mock.calls[1]).toEqual(['ana', false])
  })

  it('si falla muestra el error', async () => {
    vi.mocked(setArtistEndorsement).mockRejectedValueOnce(new Error('Sin permiso'))
    renderWithProviders(<EndorsementToggle slug="ana" endorsed={false} />)
    fireEvent.click(getButton('Marcar respaldo'))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('Sin permiso'))
  })
})
