/**
 * El consentimiento y el cuestionario del piloto (#515), dentro de la plataforma. Los textos los da el backend
 * (`GET pilot/questionnaire/`), los mismos de la app y del `Formato_participante.docx`; aquí van los tipos y lo que
 * arma cada envío.
 */
import { SIN_CONEXION_PILOTO } from '@/hooks/usePilot'
import { getServerDetail } from '@/utils/apiError'

import type { Perfil } from './sesion'

/** Los textos no cambian durante la prueba: se piden una vez y los comparten el consentimiento y el cuestionario. */
export const CLAVE_CUESTIONARIO = ['pilot', 'questionnaire'] as const

/**
 * El mensaje de un envío rechazado que no es de un campo: el motivo del servidor (409: «ya está firmado»…) o, sin
 * respuesta, el de sin conexión. Con errores por campo, cada uno va en su campo.
 */
export function mensajeGeneral(error: unknown, errores: Record<string, string>): string | null {
  if (!error) return null
  return getServerDetail(error) ?? (Object.keys(errores).length ? null : SIN_CONEXION_PILOTO)
}

/** Claves de las preguntas de «Su forma de trabajar hoy». */
export type ClaveMinutos = 'minObra' | 'minEvento' | 'minMusico' | 'minVenta'
export type SiTalVezNo = 'Sí' | 'Tal vez' | 'No'

export interface Cuestionario {
  consent_text: string
  /** Títulos y textos de ayuda por clave: `nombre`, `sus`, `minObra`… */
  questions: Record<string, string>
  sus_items: string[]
  photos: string[]
  app_usage: string[]
  yes_maybe_no: SiTalVezNo[]
  /** Las actividades de «Su forma de trabajar hoy» que le corresponden a cada perfil. */
  comparison: Record<Perfil, ClaveMinutos[]>
}

export interface Consentimiento {
  autorizo: boolean
  nombre: string
  documento: string
  nombreEnDocumento: boolean | null
  fotos: string
  /** La firma dibujada, como data URL PNG; null si todavía no firma. */
  firma: string | null
}

export const consentimientoVacio = (): Consentimiento => ({
  autorizo: false,
  nombre: '',
  documento: '',
  nombreEnDocumento: null,
  fotos: '',
  firma: null,
})

export interface Respuestas {
  municipio: string
  usoApps: string
  minutos: Partial<Record<ClaveMinutos, string>>
  /** Las 10 afirmaciones del SUS, de 1 a 5; null mientras no se responde. */
  sus: (number | null)[]
  util: string
  utilPorque: string
  usaria: string
  usariaPorque: string
  masUtil: string
  masDificil: string
  comentarios: string
}

export const respuestasVacias = (): Respuestas => ({
  municipio: '',
  usoApps: '',
  minutos: {},
  sus: Array<number | null>(10).fill(null),
  util: '',
  utilPorque: '',
  usaria: '',
  usariaPorque: '',
  masUtil: '',
  masDificil: '',
  comentarios: '',
})

/** Lo que se manda al backend: los minutos vacíos van vacíos («No lo hace») y los textos, sin espacios de sobra. */
export function paraEnviar(r: Respuestas, deSuPerfil: ClaveMinutos[]) {
  return {
    municipio: r.municipio.trim(),
    usoApps: r.usoApps,
    ...Object.fromEntries(deSuPerfil.map((clave) => [clave, (r.minutos[clave] ?? '').trim()])),
    sus: r.sus,
    util: r.util,
    utilPorque: r.utilPorque.trim(),
    usaria: r.usaria,
    usariaPorque: r.usariaPorque.trim(),
    masUtil: r.masUtil.trim(),
    masDificil: r.masDificil.trim(),
    comentarios: r.comentarios.trim(),
  }
}
