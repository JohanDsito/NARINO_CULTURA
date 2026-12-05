import { useState, type FormEvent } from 'react'
import { useMutation, useQueryClient } from '@tanstack/react-query'
import { toast } from 'sonner'

import { openClaim } from '@/api/claims.api'
import { FormField } from '@/components/forms'
import { errorDeFotos } from '@/components/reclamos/validar-fotos'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Textarea } from '@/components/ui/textarea'
import { LARGO } from '@/constants/limites'
import { TEXTOS_RECLAMO } from '@/constants/textos-reclamo'
import { useUnSoloEnvio } from '@/hooks/useUnSoloEnvio'
import type { ClaimReason, Shipment } from '@/types'
import { getApiErrorMessage } from '@/utils/apiError'
import { IMAGEN } from '@/utils/archivos'

const MAX_FOTOS = 5
// El retracto es «sin dar razones» y cancelar no necesita explicación; los demás cuentan qué pasó (OpenClaimSerializer)
const SIN_EXPLICACION: ClaimReason[] = ['RETRACTO', 'CANCELAR']

const AYUDA: Partial<Record<ClaimReason, string>> = {
  CANCELAR: 'Le pedimos al artista que acepte. Si ya pasó su plazo de despacho, se cancela de una vez.',
  RETRACTO:
    'Tienes derecho a devolverla sin dar razones hasta 5 días hábiles después de recibirla. El envío de la devolución lo pagas tú.',
}

/** «Tengo un problema»: el motivo (los que aplican hoy al pedido), qué pasó y hasta 5 fotos. */
export function TengoUnProblema({ envio }: { envio: Shipment }) {
  const queryClient = useQueryClient()
  const motivos = envio.claim_reasons ?? []
  const [abierto, setAbierto] = useState(false)
  const [motivo, setMotivo] = useState<ClaimReason | ''>(motivos.length === 1 ? motivos[0].code : '')
  const [que, setQue] = useState('')
  const [fotos, setFotos] = useState<File[]>([])
  const [errores, setErrores] = useState<Record<string, string>>({})

  // Con «Cancelar» no se muestran qué pasó ni las fotos: tampoco se validan ni se mandan, aunque se hayan elegido antes
  const cancelar = motivo === 'CANCELAR'
  const abrir = useMutation({
    mutationFn: () =>
      openClaim(envio.id, {
        reason: motivo as ClaimReason,
        description: cancelar ? '' : que.trim(),
        photos: cancelar ? [] : fotos,
      }),
    onSuccess: async () => {
      setAbierto(false)
      await Promise.all([
        queryClient.invalidateQueries({ queryKey: ['order'] }),
        queryClient.invalidateQueries({ queryKey: ['orders'] }),
      ])
      toast.success(cancelar ? 'Enviamos tu solicitud de cancelación.' : 'Recibimos tu reporte.')
    },
    onError: (error) => toast.error(getApiErrorMessage(error)),
  })
  const enviarUnaVez = useUnSoloEnvio(() => abrir.mutateAsync())

  if (motivos.length === 0) return null
  if (!abierto) {
    return (
      <Button size="sm" variant="outline" onClick={() => setAbierto(true)}>
        {TEXTOS_RECLAMO.tengoUnProblema}
      </Button>
    )
  }

  const explicacionOpcional = motivo !== '' && SIN_EXPLICACION.includes(motivo)
  const enviar = (e: FormEvent) => {
    e.preventDefault()
    const nuevos: Record<string, string> = {}
    if (!motivo) nuevos.motivo = 'Elige qué pasó.'
    if (motivo && !explicacionOpcional && !que.trim()) nuevos.que = 'Cuéntanos qué pasó.'
    const errorFotos = cancelar ? null : errorDeFotos(fotos, MAX_FOTOS)
    if (errorFotos) nuevos.fotos = errorFotos
    setErrores(nuevos)
    if (Object.keys(nuevos).length === 0) void enviarUnaVez(undefined)
  }

  const id = `reclamo-${envio.id}`
  return (
    <form onSubmit={enviar} noValidate aria-label={TEXTOS_RECLAMO.tengoUnProblema} className="space-y-3 rounded-input border border-border p-3">
      <fieldset>
        <legend className="mb-1 font-medium text-text-primary">¿Qué pasó?</legend>
        <div className="flex flex-col gap-1">
          {motivos.map((m) => (
            <label key={m.code} className="flex items-center gap-2 text-text-primary">
              <input
                type="radio"
                name={`${id}-motivo`}
                value={m.code}
                checked={motivo === m.code}
                onChange={() => setMotivo(m.code)}
                className="h-4 w-4 text-azul focus:ring-azul"
              />
              {m.label}
            </label>
          ))}
        </div>
        {errores.motivo && <p className="mt-1 text-xs text-error">{errores.motivo}</p>}
        {motivo && AYUDA[motivo] && <p className="mt-1 text-[13px] text-text-secondary">{AYUDA[motivo]}</p>}
      </fieldset>
      {!cancelar && (
        <>
          <FormField id={`${id}-que`} label={explicacionOpcional ? 'Cuéntanos qué pasó (opcional)' : 'Cuéntanos qué pasó'} error={errores.que}>
            <Textarea id={`${id}-que`} rows={3} value={que} maxLength={LARGO.descripcionReclamo} onChange={(e) => setQue(e.target.value)} />
          </FormField>
          <FormField id={`${id}-fotos`} label={`Fotos (opcional, hasta ${MAX_FOTOS})`} error={errores.fotos}>
            <Input
              id={`${id}-fotos`}
              type="file"
              multiple
              accept={IMAGEN.accept}
              onChange={(e) => setFotos(Array.from(e.target.files ?? []))}
            />
          </FormField>
        </>
      )}
      <div className="flex gap-2">
        <Button type="submit" size="sm" disabled={abrir.isPending}>
          {abrir.isPending ? 'Enviando…' : cancelar ? 'Pedir la cancelación' : 'Enviar'}
        </Button>
        <Button type="button" size="sm" variant="outline" disabled={abrir.isPending} onClick={() => setAbierto(false)}>
          Cancelar
        </Button>
      </div>
    </form>
  )
}
