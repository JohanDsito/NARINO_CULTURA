import axiosInstance from './axiosInstance'
import type { IdTarea } from '@/pilot/sesion'

export interface EvidenciaTarea {
  ok: boolean
  at: string | null
  detail: string
}

export interface EvidenciaPiloto {
  found: boolean
  tasks: Record<IdTarea, EvidenciaTarea>
}

/** Si la cuenta del participante cumplió el criterio de cada tarea desde `since` (el inicio de la sesión). */
export async function getPilotEvidence(email: string, since: string | null): Promise<EvidenciaPiloto> {
  const { data } = await axiosInstance.get<EvidenciaPiloto>('/api/v1/admin/pilot/evidence/', {
    params: since ? { email, since } : { email },
  })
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
