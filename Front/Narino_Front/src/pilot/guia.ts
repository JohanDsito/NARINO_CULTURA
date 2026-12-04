/**
 * Prueba piloto guiada (V-0025, #515): el participante firma el consentimiento, sigue las tareas en su propia sesión y
 * responde el cuestionario; la plataforma mide los tiempos, las ayudas, los errores y el resultado. La consola los
 * muestra en vivo, guarda las notas y los incidentes del observador y descarga el PDF y los resultados.
 */
import type { ClaveMinutos } from './cuestionario'
import type { Cliente, IdTarea, Incidente, Perfil, Resultado } from './sesion'

export type EstadoTarea = 'pendiente' | 'en_curso' | 'terminada' | 'no_pudo'

/** Un par etiqueta y valor de «Datos para esta tarea», como «Género: Salsa». */
export interface DatoTarea {
  label: string
  value: string
}

/**
 * «Datos para esta tarea» (V-0036): lo que antes dictaba el observador. Lo arma el backend según el cliente, así la
 * web y la app muestran lo mismo.
 */
export interface DatosTarea {
  items: DatoTarea[]
  notes: string[]
  /** El pago de prueba de Wompi (T5): no se cobra dinero real. */
  payment: { title: string; items: DatoTarea[]; notes: string[] } | null
  /** Material de ejemplo para descargar: imágenes de obra (T3) y un afiche (T7). */
  links: { label: string; url: string }[]
  /** Una pantalla de la plataforma, con la misma ruta en la web y en la app: la obra que compra la T5. */
  page: { label: string; path: string } | null
}

/** Una tarea tal como la devuelve el backend (`PilotGuide.state`). */
export interface TareaGuiada {
  id: IdTarea
  name: string
  instruction: string
  max_seconds: number
  status: EstadoTarea
  started_at: string | null
  finished_at: string | null
  gave_up_at: string | null
  /** Segundos para anotar: en una N, el máximo. */
  seconds: number | null
  result: Resultado
  helps: number
  errors: number
  searched: boolean
  detail: string
  /** `null` si la tarea no necesita datos (T1 y T2). */
  data: DatosTarea | null
  /** La nota del observador: solo en la consola. */
  note?: string
}

/** La prueba como la ve el participante con su código de ingreso. */
export interface SesionParticipante {
  code: string
  profile: Perfil
  client: Cliente
  linked: boolean
  started_at: string | null
  finished_at: string | null
  current: IdTarea | null
  /** Firmó el consentimiento: sin él no empieza la T1. */
  consented: boolean
  /** Respondió el cuestionario del final. */
  answered: boolean
  max_helps: number
  /** Hora del servidor al responder: el tiempo en curso se mide con ella, no con el reloj de este equipo. */
  now: string
  tasks: TareaGuiada[]
}

/** Lo que respondió el participante, como lo ve la consola. La firma nunca viene: solo si la hay. */
export interface RespuestaGuiada {
  consented_at: string | null
  full_name: string
  document: string
  has_signature: boolean
  personal_data_erased: boolean
  name_in_document: boolean | null
  photos: string
  answered_at: string | null
  municipality: string
  app_usage: string
  minutes: Record<ClaveMinutos, number | null>
  sus: (number | null)[]
  sus_score: number | null
  sus_interpretation: string
  useful: string
  useful_why: string
  would_use: string
  would_use_why: string
  most_useful: string
  hardest: string
  comments: string
}

/** Una sesión guiada vista desde la consola de administración. */
export interface SesionGuiada extends SesionParticipante {
  id: string
  join_code: string
  link_token: string
  link_used: boolean
  /** Quien creó la sesión, con su nombre completo. */
  observer: string
  participant_email: string | null
  created_at: string
  incidents: Incidente[]
  response: RespuestaGuiada | null
  /** Los datos de las tareas (V-0036): el género y la ciudad de la T4, y los ids de la obra sugerida y la subasta. */
  genre: string
  city: string
  artwork: string | null
  auction: string | null
  /** Lo que la consola avisa: la subasta o la obra dejaron de servir, o la T6 no tiene subasta. */
  warnings: string[]
  /** Solo en el detalle: el enlace de un solo uso y su QR (imagen SVG como data URI). */
  link_url?: string
  qr_data_uri?: string
}

/** La tarea que sigue (o la que está en curso); null si ya terminó todas. */
export function tareaActual(s: SesionParticipante): TareaGuiada | null {
  return s.tasks.find((t) => t.id === s.current) ?? null
}

export const NOMBRE_ESTADO: Record<EstadoTarea, string> = {
  pendiente: 'Pendiente',
  en_curso: 'En curso',
  terminada: 'Terminada',
  no_pudo: 'No pudo',
}

/** Cómo va la sesión, en pocas palabras, para la lista de la consola. */
export function resumen(s: SesionParticipante): string {
  if (s.finished_at) return s.answered ? 'Terminó la prueba y el cuestionario' : 'Terminó las tareas; falta el cuestionario'
  if (!s.consented) return 'Esperando el consentimiento'
  const actual = tareaActual(s)
  if (actual?.status === 'en_curso') return `Haciendo ${actual.id}`
  if (s.tasks.some((t) => t.started_at)) return `Va a empezar ${s.current}`
  return 'Firmó el consentimiento; aún no empieza'
}

/**
 * Segundos de la tarea: los del backend, o, si sigue en curso, los que lleva según la hora del servidor de la última
 * respuesta (`recibida` es la hora de este equipo al recibirla).
 */
export function segundosDeTarea(t: TareaGuiada, s: Pick<SesionParticipante, 'now'>, recibida: number, ahora: number): number | null {
  if (t.status !== 'en_curso' || t.started_at === null) return t.seconds
  return segundosDesde(t.started_at, s, recibida, ahora)
}

/** Segundos desde `inicio` hasta `ahora`, medidos con la hora del servidor de la última respuesta. Nunca negativos. */
export function segundosDesde(inicio: string, s: Pick<SesionParticipante, 'now'>, recibida: number, ahora: number): number {
  const horaServidor = Date.parse(s.now) + (ahora - recibida)
  return Math.max(0, Math.round((horaServidor - Date.parse(inicio)) / 1000))
}
