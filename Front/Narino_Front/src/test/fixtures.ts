import type { Cuestionario } from '@/pilot/cuestionario'
import type { RespuestaGuiada, SesionGuiada, TareaGuiada } from '@/pilot/guia'
import type { Artwork, Claim, MusicalWorkCatalogItem, Shipment } from '@/types'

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
    artist_name: 'Ana Barniz',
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
    data: null,
    ...overrides,
  }
}

/** Una sesión guiada de la consola: P01, Gestor (T1, T4 y T7), con el consentimiento firmado y sin empezar. */
export function makeSesionGuiada(overrides: Partial<SesionGuiada> = {}): SesionGuiada {
  return {
    id: 'ses-1',
    code: 'P01',
    join_code: 'ABC234',
    profile: 'Gestor',
    client: 'App Android',
    link_token: 'tok-1',
    link_used: false,
    observer: 'Valery Rosero',
    participant_email: null,
    linked: false,
    started_at: null,
    finished_at: null,
    current: 'T1',
    consented: true,
    answered: false,
    incidents: [],
    response: null,
    genre: '',
    city: '',
    artwork: null,
    auction: null,
    warnings: [],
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

/** Lo que respondió un participante, como lo ve la consola: firmó y respondió, con su nombre y documento. */
export function makeRespuestaGuiada(overrides: Partial<RespuestaGuiada> = {}): RespuestaGuiada {
  return {
    consented_at: '2026-12-02T14:52:00Z',
    full_name: 'Ana Pérez',
    document: '1085123456',
    has_signature: true,
    personal_data_erased: false,
    name_in_document: true,
    photos: 'No autorizo fotos',
    answered_at: '2026-12-02T15:25:00Z',
    municipality: 'Pasto',
    app_usage: 'Mucho',
    minutes: { minObra: null, minEvento: 20, minMusico: 30, minVenta: null },
    sus: [4, 2, 5, 1, 4, 2, 5, 1, 4, 2],
    sus_score: 85,
    sus_interpretation: 'Aceptable',
    useful: 'Sí',
    useful_why: '',
    would_use: 'Sí',
    would_use_why: '',
    most_useful: '',
    hardest: '',
    comments: '',
    ...overrides,
  }
}

/** Los textos del consentimiento y del cuestionario, como los da el backend (las afirmaciones del SUS, abreviadas). */
export const CUESTIONARIO: Cuestionario = {
  consent_text: 'Declaro que estudiantes de Ingeniería de Software…',
  questions: {
    consentimiento: 'Consentimiento informado',
    autorizo: 'Leí el consentimiento y autorizo el tratamiento de mis datos personales',
    nombre: 'Nombre completo',
    documento: 'Número de documento',
    nombreEnDocumento: '¿Autoriza que su nombre y cargo aparezcan en el documento?',
    fotos: 'Fotos de la sesión',
    firma: 'Firma',
    sobreUsted: 'Sobre usted',
    municipio: 'Municipio donde vive',
    usoApps: '¿Cuánto usa aplicaciones en el celular?',
    formaDeTrabajar: 'Su forma de trabajar hoy',
    ayudaMinutos: 'En minutos, lo que tarda hoy sin la plataforma. Deje vacío lo que no hace.',
    minObra: 'Hoy, sin la plataforma, ¿cuántos minutos tarda en publicar una obra?',
    minEvento: 'Hoy, sin la plataforma, ¿cuántos minutos tarda en publicar un evento?',
    minMusico: 'Hoy, sin la plataforma, ¿cuántos minutos tarda en encontrar un músico?',
    minVenta: 'Hoy, sin la plataforma, ¿cuántos minutos tarda en vender una obra y registrar el pago?',
    sus: 'Cuestionario SUS',
    ayudaSus: 'Pensando en su experiencia de hoy: 1 = totalmente en desacuerdo … 5 = totalmente de acuerdo.',
    utilidad: 'Utilidad de la plataforma',
    util: '¿La plataforma le sería útil para su actividad?',
    utilPorque: '¿Por qué le sería útil o no?',
    usaria: '¿La usaría?',
    usariaPorque: '¿Por qué la usaría o no?',
    masUtil: '¿Qué fue lo más útil?',
    masDificil: '¿Qué fue lo más difícil?',
    comentarios: 'Comentarios y sugerencias',
  },
  sus_items: Array.from({ length: 10 }, (_, n) => `Afirmación ${n + 1}.`),
  photos: ['Autorizo fotos sin mi cara', 'Autorizo fotos con mi cara', 'No autorizo fotos'],
  app_usage: ['Poco', 'Medio', 'Mucho'],
  yes_maybe_no: ['Sí', 'Tal vez', 'No'],
  comparison: {
    Creador: ['minObra', 'minEvento', 'minMusico', 'minVenta'],
    Comprador: ['minMusico'],
    Gestor: ['minEvento', 'minMusico'],
    'Más de uno': ['minObra', 'minEvento', 'minMusico', 'minVenta'],
  },
}

/** Envío de ejemplo (V-0037): por transportadora, por despachar. Cada prueba sobreescribe lo que necesita. */
export function makeClaim(overrides: Partial<Claim> = {}): Claim {
  return {
    id: 'c1',
    reason: 'DANADA',
    reason_display: 'Llegó dañada',
    description: 'El marco llegó partido.',
    photos: [],
    status: 'ABIERTO',
    status_display: 'Abierto',
    return_address: '',
    returned_at: null,
    decided_at: null,
    decided_by: '',
    decision_note: '',
    refund_method: '',
    refund_method_display: '',
    refunded_at: null,
    refund_reference: '',
    amount: '112000.00',
    created_at: '2026-12-07T10:00:00-05:00',
    ...overrides,
  }
}

export function makeShipment(overrides: Partial<Shipment> = {}): Shipment {
  return {
    id: 's1',
    seller_id: 'u9',
    artist_name: 'Ana Barniz',
    method: 'ENVIO',
    method_display: 'Envío por transportadora',
    zone: 'DEPARTAMENTO',
    cost: '12000.00',
    recipient_name: 'Carmen',
    recipient_phone: '3001234567',
    municipality: '52356',
    municipality_name: 'Ipiales',
    department_name: 'Nariño',
    address_line: 'Carrera 6 # 12-40',
    neighborhood: '',
    instructions: '',
    pickup_address: null,
    pickup_schedule: null,
    pickup_code: '',
    dispatch_days: 5,
    dispatch_due_date: null,
    status: 'POR_DESPACHAR',
    status_display: 'Por despachar',
    carrier: '',
    carrier_display: '',
    tracking_number: '',
    tracking_url: '',
    proof_image_url: '',
    delivery_confirmed_by: '',
    shipped_at: null,
    ready_at: null,
    delivered_at: null,
    claim: null,
    claim_reasons: [],
    ...overrides,
  }
}

/** Obra del catálogo de música, sin video ni audio ni portada; cada prueba agrega lo que necesita. */
export function makeObraMusical(overrides: Partial<MusicalWorkCatalogItem> = {}): MusicalWorkCatalogItem {
  return {
    id: 'm1',
    musician: 'p1',
    title: 'Guaneña',
    work_type: 'STUDIO',
    youtube_url: '',
    soundcloud_embed: '',
    spotify_track_url: '',
    audio_file: '',
    thumbnail: '',
    description: '',
    views_count: 0,
    is_featured: false,
    created_at: '2026-12-06T15:00:00Z',
    updated_at: '2026-12-06T15:00:00Z',
    musician_name: 'Banda del Galeras',
    musician_slug: 'banda-del-galeras',
    musician_image_url: '',
    ...overrides,
  }
}
