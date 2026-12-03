import axiosInstance from './axiosInstance'
import type { Consentimiento, Cuestionario } from '@/pilot/cuestionario'
import type { SesionGuiada, SesionParticipante } from '@/pilot/guia'
import type { Cliente, Incidente, Perfil } from '@/pilot/sesion'

/** Solo el perfil y el cliente: el código (P01…) es el siguiente libre y el observador, quien crea la sesión. */
export interface NuevaSesionGuiada {
  profile: Perfil
  client: Cliente
}

const SESIONES = '/api/v1/admin/pilot/sessions/'

/** Las sesiones guiadas de la consola, con sus tareas, notas, incidentes y respuestas. */
export async function getPilotSessions(): Promise<SesionGuiada[]> {
  const { data } = await axiosInstance.get<SesionGuiada[]>(SESIONES)
  return data
}

/** Una sesión con su enlace de un solo uso y el QR para entrar. */
export async function getPilotSession(id: string): Promise<SesionGuiada> {
  const { data } = await axiosInstance.get<SesionGuiada>(`${SESIONES}${id}/`)
  return data
}

/** Crea la sesión de un participante; la respuesta trae el QR, el enlace y el código de respaldo. */
export async function createPilotSession(nueva: NuevaSesionGuiada): Promise<SesionGuiada> {
  const { data } = await axiosInstance.post<SesionGuiada>(SESIONES, nueva)
  return data
}

export async function deletePilotSession(id: string): Promise<void> {
  await axiosInstance.delete(`${SESIONES}${id}/`)
}

/** La nota del observador en una tarea: queda en la base, no en este navegador. */
export async function savePilotNote(id: string, tarea: string, nota: string): Promise<void> {
  await axiosInstance.put(`${SESIONES}${id}/notes/${tarea}/`, { note: nota })
}

export async function addPilotIncident(id: string, incidente: Omit<Incidente, 'id'>): Promise<void> {
  await axiosInstance.post(`${SESIONES}${id}/incidents/`, incidente)
}

export async function deletePilotIncident(id: string, incidente: string): Promise<void> {
  await axiosInstance.delete(`${SESIONES}${id}/incidents/${incidente}/`)
}

/** Descarga un archivo de la consola (va con la sesión del administrador, no por un enlace público). */
async function descargar(url: string, nombre: string) {
  const { data } = await axiosInstance.get<Blob>(url, { responseType: 'blob' })
  const enlace = document.createElement('a')
  enlace.href = URL.createObjectURL(data)
  enlace.download = nombre
  enlace.click()
  URL.revokeObjectURL(enlace.href)
}

/** El formato del participante en PDF, con su consentimiento firmado, las tareas y las respuestas. */
export function downloadPilotPdf(sesion: Pick<SesionGuiada, 'id' | 'code'>) {
  return descargar(`${SESIONES}${sesion.id}/pdf/`, `piloto-${sesion.code}.pdf`)
}

/** `Resultados_piloto.xlsx` lleno con todas las sesiones, solo con sus códigos. */
export function downloadPilotResults() {
  return descargar('/api/v1/admin/pilot/results/', 'resultados-piloto.xlsx')
}

/** «Borrar datos personales del piloto»: el nombre, el documento y la firma de todas las respuestas. */
export async function erasePilotPersonalData(): Promise<number> {
  const { data } = await axiosInstance.delete<{ erased: number }>('/api/v1/admin/pilot/personal-data/')
  return data.erased
}

export type AccionPiloto = 'start' | 'help' | 'give-up' | 'error' | 'search' | 'link'

const participante = (codigo: string) => `/api/v1/pilot/${encodeURIComponent(codigo)}/`

/** La prueba del participante con su código de ingreso (sin sesión iniciada). */
export async function getPilotParticipant(codigo: string): Promise<SesionParticipante> {
  const { data } = await axiosInstance.get<SesionParticipante>(participante(codigo))
  return data
}

/** El QR o el enlace: sirve una vez y devuelve la prueba con su código de ingreso, con el que se sigue. */
export async function redeemPilotLink(token: string): Promise<SesionParticipante & { join_code: string }> {
  const { data } = await axiosInstance.post<SesionParticipante & { join_code: string }>(
    `/api/v1/pilot/link/${encodeURIComponent(token)}/`,
  )
  return data
}

/** «Empezar», «Necesito ayuda», «No pude», un error, la búsqueda de la T4 o enlazar la cuenta: devuelve la prueba. */
export async function pilotAction(codigo: string, accion: AccionPiloto): Promise<SesionParticipante> {
  const { data } = await axiosInstance.post<SesionParticipante>(`${participante(codigo)}${accion}/`)
  return data
}

/** Los textos del consentimiento y del cuestionario, los mismos de la app. */
export async function getPilotQuestionnaire(): Promise<Cuestionario> {
  const { data } = await axiosInstance.get<Cuestionario>('/api/v1/pilot/questionnaire/')
  return data
}

export async function sendPilotConsent(codigo: string, consentimiento: Consentimiento): Promise<SesionParticipante> {
  const { data } = await axiosInstance.post<SesionParticipante>(`${participante(codigo)}consent/`, consentimiento)
  return data
}

export async function sendPilotAnswers(codigo: string, respuestas: object): Promise<SesionParticipante> {
  const { data } = await axiosInstance.post<SesionParticipante>(`${participante(codigo)}answers/`, respuestas)
  return data
}
