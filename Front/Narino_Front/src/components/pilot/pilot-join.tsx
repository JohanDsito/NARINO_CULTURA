import { useState } from 'react'
import { useMutation, useQueryClient } from '@tanstack/react-query'
import { useNavigate } from 'react-router-dom'

import { getPilotParticipant } from '@/api/pilot.api'
import { FormField } from '@/components/forms'
import { Button } from '@/components/ui/button'
import { ConfirmDialog } from '@/components/ui/confirm-dialog'
import { Input } from '@/components/ui/input'
import { SIN_CONEXION_PILOTO, clavePiloto } from '@/hooks/usePilot'
import { usePilotStore } from '@/store/pilotStore'
import { getServerDetail } from '@/utils/apiError'

/**
 * «Vengo a la prueba piloto», en el inicio de sesión: el respaldo del QR (#515). Pide el código de ingreso que dicta el
 * observador, deja al navegador en el modo piloto y lleva al consentimiento si falta. Ya dentro de una prueba, no
 * aparece.
 */
export function PilotJoin() {
  const codigoActual = usePilotStore((s) => s.codigo)
  const entrar = usePilotStore((s) => s.entrar)
  const queryClient = useQueryClient()
  const navigate = useNavigate()
  const [abierto, setAbierto] = useState(false)
  const [codigo, setCodigo] = useState('')

  const unirse = useMutation({
    mutationFn: (limpio: string) => getPilotParticipant(limpio).then((sesion) => ({ limpio, sesion })),
    onSuccess: ({ limpio, sesion }) => {
      queryClient.setQueryData(clavePiloto(limpio), sesion)
      entrar(limpio)
      setAbierto(false)
      if (!sesion.consented) navigate('/piloto/consentimiento')
    },
  })

  if (codigoActual) return null

  const limpio = codigo.trim().toUpperCase()
  const error = unirse.error ? (getServerDetail(unirse.error) ?? SIN_CONEXION_PILOTO) : undefined

  return (
    <>
      <Button type="button" variant="ghost" size="sm" onClick={() => setAbierto(true)}>
        Vengo a la prueba piloto
      </Button>
      <ConfirmDialog
        open={abierto}
        title="Prueba piloto"
        confirmLabel="Entrar"
        isPending={unirse.isPending}
        confirmDisabled={!limpio}
        onConfirm={() => unirse.mutate(limpio)}
        onCancel={() => {
          setAbierto(false)
          unirse.reset()
        }}
      >
        <FormField id="codigo-piloto" label="Código de la prueba" hint="Te lo da quien te acompaña." error={error}>
          <Input id="codigo-piloto" value={codigo} maxLength={6} autoComplete="off" onChange={(e) => setCodigo(e.target.value)} />
        </FormField>
      </ConfirmDialog>
    </>
  )
}
