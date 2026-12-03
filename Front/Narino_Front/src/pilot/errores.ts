import type { AxiosError } from 'axios'

import axiosInstance from '@/api/axiosInstance'

/** Respuestas que cuentan como error del participante: la plataforma rechazó lo que mandó. */
const RECHAZOS = new Set([400, 403, 409, 422])

/**
 * Llama a `alRechazo` con cada dato que la plataforma rechace (menos las llamadas de la propia prueba piloto).
 * Devuelve cómo dejar de escuchar.
 */
export function escucharRechazos(alRechazo: () => void): () => void {
  const id = axiosInstance.interceptors.response.use(undefined, (error: AxiosError) => {
    const estado = error.response?.status ?? 0
    const deLaPrueba = (error.config?.url ?? '').includes('/api/v1/pilot/')
    if (RECHAZOS.has(estado) && !deLaPrueba) alRechazo()
    return Promise.reject(error)
  })
  return () => axiosInstance.interceptors.response.eject(id)
}
