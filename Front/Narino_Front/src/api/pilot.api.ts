import axiosInstance from './axiosInstance'
import type { SesionGuiada, SesionParticipante } from '@/pilot/guia'
import type { Cliente, Perfil } from '@/pilot/sesion'

export interface NuevaSesionGuiada {
  code: string
  profile: Perfil
  client: Cliente
  observer: string
}

const SESIONES = '/api/v1/admin/pilot/sessions/'

/** Las sesiones guiadas de la consola, con sus tareas y la hora del servidor. */
export async function getPilotSessions(): Promise<SesionGuiada[]> {
  const { data } = await axiosInstance.get<SesionGuiada[]>(SESIONES)
  return data
}

/** Crea la sesión de un participante; la respuesta trae el código de ingreso que se le dicta. */
export async function createPilotSession(nueva: NuevaSesionGuiada): Promise<SesionGuiada> {
  const { data } = await axiosInstance.post<SesionGuiada>(SESIONES, nueva)
  return data
}

export async function deletePilotSession(id: string): Promise<void> {
  await axiosInstance.delete(`${SESIONES}${id}/`)
}

export type AccionPiloto = 'start' | 'help' | 'give-up' | 'error' | 'search' | 'link'

const participante = (codigo: string) => `/api/v1/pilot/${encodeURIComponent(codigo)}/`

/** La prueba del participante con su código de ingreso (sin sesión iniciada). */
export async function getPilotParticipant(codigo: string): Promise<SesionParticipante> {
  const { data } = await axiosInstance.get<SesionParticipante>(participante(codigo))
  return data
}

/** «Empezar», «Necesito ayuda», «No pude», un error, la búsqueda de la T4 o enlazar la cuenta: devuelve la prueba. */
export async function pilotAction(codigo: string, accion: AccionPiloto): Promise<SesionParticipante> {
  const { data } = await axiosInstance.post<SesionParticipante>(`${participante(codigo)}${accion}/`)
  return data
}

/**
 * Envía la sesión a la hoja de Google del equipo (web app de Apps Script, `docs/piloto/apps-script`). Va como texto
 * plano para que el navegador no pida permiso previo (CORS); la clave evita que cualquiera escriba en la hoja.
 */
export async function enviarALaHoja(url: string, clave: string, sesion: object): Promise<void> {
  const respuesta = await fetch(url, {
    method: 'POST',
    headers: { 'Content-Type': 'text/plain;charset=utf-8' },
    body: JSON.stringify({ clave, sesion }),
  })
  const datos = (await respuesta.json()) as { ok: boolean; error?: string }
  if (!datos.ok) throw new Error(datos.error ?? 'La hoja no aceptó el envío.')
}
