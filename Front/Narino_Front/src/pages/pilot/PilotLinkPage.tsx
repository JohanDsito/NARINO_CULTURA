import { useEffect, useRef } from 'react'
import { useMutation, useQueryClient } from '@tanstack/react-query'
import { useNavigate, useParams } from 'react-router-dom'

import { redeemPilotLink } from '@/api/pilot.api'
import { PilotJoin } from '@/components/pilot/pilot-join'
import { SIN_CONEXION_PILOTO, clavePiloto } from '@/hooks/usePilot'
import { usePilotStore } from '@/store/pilotStore'
import { getServerDetail } from '@/utils/apiError'

import { PaginaPiloto } from './pilot-comun'

/**
 * `/piloto/<token>`: la dirección del QR o del enlace que manda el observador (#515). Sirve una sola vez: deja este
 * navegador en el modo piloto, con el código de ingreso, y lleva al consentimiento. Si ya se usó o venció, ofrece
 * entrar con el código de respaldo; pero si este navegador ya está en una prueba (6-dic: dos participantes volvieron a
 * tocar el enlace de WhatsApp y vieron el error estando ya dentro), sigue en ella.
 */
export default function PilotLinkPage() {
  const { token = '' } = useParams()
  const navigate = useNavigate()
  const queryClient = useQueryClient()
  const entrar = usePilotStore((s) => s.entrar)
  const canjear = useMutation({
    mutationFn: redeemPilotLink,
    onSuccess: ({ join_code: codigo, ...prueba }) => {
      queryClient.setQueryData(clavePiloto(codigo), prueba)
      entrar(codigo)
      navigate(prueba.consented ? '/' : '/piloto/consentimiento', { replace: true })
    },
    // El consentimiento lleva a la tarea en curso si ya se firmó
    onError: () => {
      if (usePilotStore.getState().codigo) navigate('/piloto/consentimiento', { replace: true })
    },
  })
  const enPrueba = usePilotStore((s) => s.codigo !== null)
  const { mutate } = canjear

  // Una sola vez, aunque React monte dos veces en desarrollo: el enlace no se puede volver a usar
  const pedido = useRef(false)
  useEffect(() => {
    if (pedido.current) return
    pedido.current = true
    mutate(token)
  }, [mutate, token])

  return (
    <PaginaPiloto titulo="Prueba piloto">
      {canjear.isError && !enPrueba ? (
        <>
          <p role="alert" className="text-sm text-error">
            {getServerDetail(canjear.error) ?? SIN_CONEXION_PILOTO}
          </p>
          <div>
            <PilotJoin />
          </div>
        </>
      ) : (
        <p className="text-sm text-text-secondary">Entrando a la prueba…</p>
      )}
    </PaginaPiloto>
  )
}
