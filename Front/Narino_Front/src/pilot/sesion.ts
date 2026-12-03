/**
 * Sesión de la prueba piloto (Apéndice C, Tabla 38) con el formato de la hoja de Google del equipo. Con la prueba
 * guiada (`guia.ts`) los tiempos y conteos vienen del backend; aquí queda el formato común y la fila para la hoja.
 */

export type Perfil = 'Creador' | 'Comprador' | 'Gestor' | 'Más de uno'
export type Cliente = 'App Android' | 'Web'
export type Resultado = 'S' | 'A' | 'N' | ''
export type IdTarea = 'T1' | 'T2' | 'T3' | 'T4' | 'T5' | 'T6' | 'T7'

export interface DefTarea {
  id: IdTarea
  nombre: string
  /** Tiempo máximo en segundos (Tabla 38). */
  maximo: number
  perfiles: Perfil[]
}

/** Las tareas T1 a T7 con su tiempo máximo y a qué perfil aplican, como en el protocolo y el formato. */
export const TAREAS: DefTarea[] = [
  { id: 'T1', nombre: 'Registrarse y verificar la cuenta', maximo: 240, perfiles: ['Creador', 'Comprador', 'Gestor', 'Más de uno'] },
  { id: 'T2', nombre: 'Crear el perfil artístico', maximo: 180, perfiles: ['Creador', 'Más de uno'] },
  { id: 'T3', nombre: 'Publicar una obra y mejorar su descripción con IA', maximo: 240, perfiles: ['Creador', 'Más de uno'] },
  { id: 'T4', nombre: 'Seguir a un artista y buscar un músico', maximo: 180, perfiles: ['Creador', 'Comprador', 'Gestor', 'Más de uno'] },
  { id: 'T5', nombre: 'Comprar una obra con el pago de prueba', maximo: 180, perfiles: ['Comprador', 'Más de uno'] },
  { id: 'T6', nombre: 'Pujar en una subasta activa', maximo: 120, perfiles: ['Comprador', 'Más de uno'] },
  { id: 'T7', nombre: 'Crear un evento a partir de un afiche', maximo: 180, perfiles: ['Creador', 'Gestor', 'Más de uno'] },
]

export const MODULOS = ['Cuenta', 'Perfil', 'Obras', 'Búsqueda y música', 'Compra y pago', 'Subastas', 'Eventos', 'Otro'] as const

export interface RegistroTarea {
  aplica: boolean
  /** Instante (ms) en que arrancó el cronómetro y en que se detuvo. */
  inicio: number | null
  fin: number | null
  resultado: Resultado
  errores: number
  ayudas: number
  nota: string
}

export interface Incidente {
  tarea: IdTarea
  modulo: (typeof MODULOS)[number]
  quepaso: string
  severidad: 1 | 2 | 3
}

export interface Sesion {
  codigo: string
  /** Quien conduce la sesión, como en el formato. */
  observador: string
  correo: string
  perfil: Perfil
  cliente: Cliente
  /** Inicio de la sesión (ISO): la evidencia de la plataforma solo cuenta lo que pasó desde aquí. */
  inicio: string | null
  tareas: Record<IdTarea, RegistroTarea>
  incidentes: Incidente[]
}

const tareaVacia = (aplica: boolean): RegistroTarea => ({
  aplica,
  inicio: null,
  fin: null,
  resultado: '',
  errores: 0,
  ayudas: 0,
  nota: '',
})

export function aplicaA(perfil: Perfil, tarea: DefTarea) {
  return tarea.perfiles.includes(perfil)
}

export function sesionNueva(perfil: Perfil = 'Creador'): Sesion {
  return {
    codigo: '',
    observador: '',
    correo: '',
    perfil,
    cliente: 'App Android',
    inicio: null,
    tareas: Object.fromEntries(TAREAS.map((t) => [t.id, tareaVacia(aplicaA(perfil, t))])) as Sesion['tareas'],
    incidentes: [],
  }
}

/** Segundos del cronómetro de una tarea: hasta `ahora` si sigue corriendo. */
export function segundos(tarea: RegistroTarea, ahora: number): number | null {
  if (tarea.inicio === null) return null
  return Math.round(((tarea.fin ?? ahora) - tarea.inicio) / 1000)
}

/** Como en el formato: en una tarea N se anota el tiempo máximo. */
export function segundosParaAnotar(def: DefTarea, tarea: RegistroTarea): number | null {
  if (tarea.resultado === 'N') return def.maximo
  return tarea.fin === null ? null : segundos(tarea, tarea.fin)
}

export function formatoReloj(total: number | null) {
  if (total === null) return '–:–'
  const m = Math.floor(total / 60)
  const s = total % 60
  return `${m}:${String(s).padStart(2, '0')}`
}

/**
 * Lo que se envía a la hoja «Monitoreo»: una fila por participante, sin el nombre ni el documento del participante
 * (solo el código). `fin` es la hora de cierre de la sesión.
 */
export function paraLaHoja(
  sesion: Sesion,
  evidencia: Partial<Record<IdTarea, { ok: boolean; detail: string }>> = {},
  fin: string | null = null,
) {
  return {
    codigo: sesion.codigo,
    observador: sesion.observador.trim(),
    fin,
    correo: sesion.correo.trim(),
    perfil: sesion.perfil,
    cliente: sesion.cliente,
    inicio: sesion.inicio,
    tareas: TAREAS.map((t) => {
      const r = sesion.tareas[t.id]
      return {
        id: t.id,
        aplica: r.aplica,
        resultado: r.aplica ? r.resultado : '',
        segundos: r.aplica ? segundosParaAnotar(t, r) : null,
        errores: r.aplica ? r.errores : null,
        ayudas: r.aplica ? r.ayudas : null,
        nota: r.aplica ? r.nota.trim() : '',
        verificado: evidencia[t.id]?.ok ?? null,
        evidencia: evidencia[t.id]?.detail ?? '',
      }
    }),
    incidentes: sesion.incidentes.map((i) => ({ ...i, quepaso: i.quepaso.trim() })),
  }
}
