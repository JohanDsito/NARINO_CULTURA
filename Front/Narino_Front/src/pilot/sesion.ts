/** Lo común de la prueba piloto (Apéndice C, Tabla 38): perfiles, clientes, tareas, módulos y el formato del reloj. */

export type Perfil = 'Creador' | 'Comprador' | 'Gestor' | 'Más de uno'
export type Cliente = 'App Android' | 'Web'
export type Resultado = 'S' | 'A' | 'N' | ''
export type IdTarea = 'T1' | 'T2' | 'T3' | 'T4' | 'T5' | 'T6' | 'T7'

export const PERFILES: Perfil[] = ['Creador', 'Comprador', 'Gestor', 'Más de uno']

export const MODULOS = ['Cuenta', 'Perfil', 'Obras', 'Búsqueda y música', 'Compra y pago', 'Subastas', 'Eventos', 'Otro'] as const

/** Un incidente que anota el observador, como en el formato: tarea (o ninguna), módulo, qué pasó y severidad. */
export interface Incidente {
  id: string
  task: IdTarea | ''
  module: string
  what: string
  severity: 1 | 2 | 3
}

export function formatoReloj(total: number | null) {
  if (total === null) return '–:–'
  const m = Math.floor(total / 60)
  const s = total % 60
  return `${m}:${String(s).padStart(2, '0')}`
}
