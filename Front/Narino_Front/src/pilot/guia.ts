/**
 * Prueba piloto guiada (V-0025): el participante sigue las tareas en su propia sesión y la plataforma mide los
 * tiempos, las ayudas, los errores y el resultado. La consola solo los muestra; el observador agrega las notas y los
 * incidentes, que viven en su navegador hasta que envía la fila a la hoja de Google.
 */
import { TAREAS, paraLaHoja, sesionNueva, type Cliente, type IdTarea, type Incidente, type Perfil, type Resultado, type Sesion } from './sesion'

export type EstadoTarea = 'pendiente' | 'en_curso' | 'terminada' | 'no_pudo'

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
}

/** Una sesión guiada vista desde la consola de administración. */
export interface SesionGuiada {
  id: string
  code: string
  join_code: string
  profile: Perfil
  client: Cliente
  observer: string
  participant_email: string | null
  linked: boolean
  started_at: string | null
  finished_at: string | null
  current: IdTarea | null
  max_helps: number
  /** Hora del servidor al responder: el tiempo en curso se mide con ella, no con el reloj de este equipo. */
  now: string
  created_at: string
  tasks: TareaGuiada[]
}

export const NOMBRE_ESTADO: Record<EstadoTarea, string> = {
  pendiente: 'Pendiente',
  en_curso: 'En curso',
  terminada: 'Terminada',
  no_pudo: 'No pudo',
}

/** Cómo va la sesión, en pocas palabras, para la lista de la consola. */
export function resumen(s: SesionGuiada): string {
  if (s.finished_at) return 'Terminó la prueba'
  const actual = s.tasks.find((t) => t.id === s.current)
  if (actual?.status === 'en_curso') return `Haciendo ${actual.id}`
  if (s.tasks.some((t) => t.started_at)) return `Va a empezar ${s.current}`
  return s.linked ? 'Entró con su cuenta; aún no empieza' : 'Esperando al participante'
}

/**
 * Segundos de la tarea: los del backend, o, si sigue en curso, los que lleva según la hora del servidor de la última
 * respuesta (`recibida` es la hora de este equipo al recibirla).
 */
export function segundosDeTarea(t: TareaGuiada, s: SesionGuiada, recibida: number, ahora: number): number | null {
  if (t.status !== 'en_curso' || t.started_at === null) return t.seconds
  const horaServidor = Date.parse(s.now) + (ahora - recibida)
  return Math.max(0, Math.round((horaServidor - Date.parse(t.started_at)) / 1000))
}

/** Lo que falta para poder enviar la sesión a la hoja. */
export function faltaParaEnviar(s: SesionGuiada): string[] {
  const pendientes = s.tasks.filter((t) => !t.result).map((t) => t.id)
  return pendientes.length ? [`El participante aún no termina: ${pendientes.join(', ')}.`] : []
}

/** Notas por tarea e incidentes que agrega el observador. */
export interface Anotaciones {
  notas: Partial<Record<IdTarea, string>>
  incidentes: Incidente[]
}

const sinAnotaciones = (): Anotaciones => ({ notas: {}, incidentes: [] })
const clave = (id: string) => `piloto.anotaciones.${id}`

export function leerAnotaciones(id: string): Anotaciones {
  try {
    const guardadas = localStorage.getItem(clave(id))
    return guardadas ? { ...sinAnotaciones(), ...(JSON.parse(guardadas) as Partial<Anotaciones>) } : sinAnotaciones()
  } catch {
    // Algo dañado o un navegador sin almacenamiento: se empieza sin notas
    return sinAnotaciones()
  }
}

export function guardarAnotaciones(id: string, anotaciones: Anotaciones) {
  try {
    localStorage.setItem(clave(id), JSON.stringify(anotaciones))
  } catch {
    // Sin almacenamiento las notas quedan solo en la pantalla hasta enviarlas
  }
}

export function borrarAnotaciones(id: string) {
  try {
    localStorage.removeItem(clave(id))
  } catch {
    // Nada que borrar
  }
}

/**
 * La fila para la hoja «Monitoreo», con el mismo formato de siempre (el Apps Script no cambia): los tiempos, las
 * ayudas, los errores y el resultado salen del backend; las notas y los incidentes, del observador.
 */
export function filaDeLaGuia(s: SesionGuiada, anotaciones: Anotaciones) {
  const base = sesionNueva(s.profile)
  const tareas = { ...base.tareas }
  for (const def of TAREAS) {
    const t = s.tasks.find((x) => x.id === def.id)
    tareas[def.id] = t
      ? {
          aplica: true,
          // Un cronómetro de 0 a los segundos del backend: la hoja recibe exactamente esos segundos
          inicio: t.seconds === null ? null : 0,
          fin: t.seconds === null ? null : t.seconds * 1000,
          resultado: t.result,
          errores: t.errors,
          ayudas: t.helps,
          nota: anotaciones.notas[def.id] ?? '',
        }
      : { ...tareas[def.id], aplica: false }
  }
  const sesion: Sesion = {
    ...base,
    codigo: s.code,
    observador: s.observer,
    correo: s.participant_email ?? '',
    cliente: s.client,
    inicio: s.started_at,
    tareas,
    incidentes: anotaciones.incidentes,
  }
  const evidencia = Object.fromEntries(s.tasks.map((t) => [t.id, { ok: t.status === 'terminada', detail: t.detail }]))
  return paraLaHoja(sesion, evidencia, s.finished_at)
}
