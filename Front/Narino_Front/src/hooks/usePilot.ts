import { useEffect } from 'react'
import { useQuery } from '@tanstack/react-query'
import axios from 'axios'

import { getPilotParticipant } from '@/api/pilot.api'
import { tareaActual, type SesionParticipante } from '@/pilot/guia'
import { usePilotStore } from '@/store/pilotStore'

/** Clave de la prueba en la caché, por código: una respuesta de otro código (o tras salir) no se mezcla. */
export const clavePiloto = (codigo: string | null) => ['pilot', codigo] as const

/** Mensaje cuando la prueba no responde y el backend no dio un motivo. Igual que en la app. */
export const SIN_CONEXION_PILOTO = 'No pudimos conectar con la prueba. Revisa la conexión e intenta de nuevo.'

const enCurso = (s?: SesionParticipante) => (s ? tareaActual(s)?.status === 'en_curso' : false)

/**
 * La prueba piloto guiada de este navegador, si está en una. Mientras corre una tarea se consulta cada 5 s: así se
 * ve cuando la plataforma detecta que terminó, o cuando se pasó del tiempo.
 */
export function usePilotSession() {
  const codigo = usePilotStore((s) => s.codigo)
  const salir = usePilotStore((s) => s.salir)
  const consulta = useQuery({
    queryKey: clavePiloto(codigo),
    queryFn: () => getPilotParticipant(codigo as string),
    enabled: codigo !== null,
    retry: false,
    refetchInterval: (q) => (enCurso(q.state.data) ? 5_000 : false),
  })

  // El código venció o la sesión se borró: el navegador sale del modo piloto
  const vencido = axios.isAxiosError(consulta.error) && consulta.error.response?.status === 404
  useEffect(() => {
    if (vencido) salir()
  }, [vencido, salir])

  return { codigo, sesion: consulta.data, recibida: consulta.dataUpdatedAt }
}
