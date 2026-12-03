import type { SesionGuiada, TareaGuiada } from '@/pilot/guia'
import type { Artwork } from '@/types'

/** Obra de ejemplo con todos los campos; cada prueba sobreescribe lo que necesita. */
export function makeArtwork(overrides: Partial<Artwork> = {}): Artwork {
  return {
    id: 'art-1',
    title: 'Volcán Galeras',
    description: 'Óleo sobre lienzo',
    price: '350000.00',
    category: 1,
    category_detail: { id: 1, name: 'Pintura', slug: 'pintura' },
    technique: 'Óleo',
    dimensions: '50x70',
    material: 'Lienzo',
    status: 'DISPONIBLE',
    main_image_url: 'https://img.test/volcan.jpg',
    ai_tags: {},
    ai_description: '',
    views_count: 0,
    images: [],
    artist: 'artist-1',
    artist_slug: 'ana-barniz',
    created_at: '2026-01-01T00:00:00Z',
    updated_at: '2026-01-01T00:00:00Z',
    ...overrides,
  }
}

export function paginated<T>(results: T[], extra: { next?: string | null; previous?: string | null; count?: number } = {}) {
  return {
    count: extra.count ?? results.length,
    next: extra.next ?? null,
    previous: extra.previous ?? null,
    results,
  }
}

/** Una página del listado de usuarios del admin (#152): con su número, la primera por defecto. */
export function paginaDeUsuarios<T>(users: T[], extra: { next?: string | null; previous?: string | null; count?: number; page?: number } = {}) {
  return { ...paginated(users, extra), page: extra.page ?? 1 }
}


/** Una tarea guiada como la devuelve el backend; por defecto, pendiente. */
export function makeTareaGuiada(overrides: Partial<TareaGuiada> = {}): TareaGuiada {
  return {
    id: 'T1',
    name: 'Registrarse y verificar la cuenta',
    instruction: 'Cree una cuenta nueva en la aplicación y entre con ella.',
    max_seconds: 240,
    status: 'pendiente',
    started_at: null,
    finished_at: null,
    gave_up_at: null,
    seconds: null,
    result: '',
    helps: 0,
    errors: 0,
    searched: false,
    detail: '',
    ...overrides,
  }
}

/** Una sesión guiada de la consola: P01, Gestor (T1, T4 y T7), recién creada. */
export function makeSesionGuiada(overrides: Partial<SesionGuiada> = {}): SesionGuiada {
  return {
    id: 'ses-1',
    code: 'P01',
    join_code: 'ABC234',
    profile: 'Gestor',
    client: 'App Android',
    observer: 'Johan',
    participant_email: null,
    linked: false,
    started_at: null,
    finished_at: null,
    current: 'T1',
    max_helps: 2,
    now: '2026-12-02T15:00:00Z',
    created_at: '2026-12-02T14:50:00Z',
    tasks: [
      makeTareaGuiada(),
      makeTareaGuiada({ id: 'T4', name: 'Seguir a un artista y buscar un músico en lenguaje natural', max_seconds: 180 }),
      makeTareaGuiada({ id: 'T7', name: 'Crear un evento a partir de un afiche', max_seconds: 180 }),
    ],
    ...overrides,
  }
}
