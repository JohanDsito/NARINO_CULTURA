import { useState, type FormEvent } from 'react'
import { useMutation, useQueryClient } from '@tanstack/react-query'
import { toast } from 'sonner'

import { acceptCancel, confirmReturnReceived, respondClaim, setReturnAddress } from '@/api/claims.api'
import { FormField } from '@/components/forms'
import { ESTADO_DEL_RECLAMO } from '@/components/reclamos/estado'
import { FotosDelReclamo } from '@/components/reclamos/fotos'
import { errorDeFotos } from '@/components/reclamos/validar-fotos'
import { Button } from '@/components/ui/button'
import { ConfirmDialog } from '@/components/ui/confirm-dialog'
import { Input } from '@/components/ui/input'
import { Textarea } from '@/components/ui/textarea'
import { LARGO } from '@/constants/limites'
import { TEXTOS_RECLAMO } from '@/constants/textos-reclamo'
import { useUnSoloEnvio } from '@/hooks/useUnSoloEnvio'
import type { Claim, Shipment } from '@/types'
import { getApiErrorMessage } from '@/utils/apiError'
import { IMAGEN } from '@/utils/archivos'

const MAX_FOTOS = 3

function useAlTerminar(mensaje: string, despues?: () => void) {
  const queryClient = useQueryClient()
  return {
    onSuccess: async () => {
      despues?.()
      await queryClient.invalidateQueries({ queryKey: ['artist-sales'] })
      toast.success(mensaje)
    },
    onError: (error: unknown) => {
      despues?.()
      toast.error(getApiErrorMessage(error))
    },
  }
}

/** Un paso con confirmación: «Aceptar la cancelación» o «Recibí la devolución». */
function PasoConfirmado({
  etiqueta,
  titulo,
  descripcion,
  hecho,
  accion,
}: {
  etiqueta: string
  titulo: string
  descripcion: string
  hecho: string
  accion: () => Promise<unknown>
}) {
  const [confirmando, setConfirmando] = useState(false)
  const paso = useMutation({ mutationFn: accion, ...useAlTerminar(hecho, () => setConfirmando(false)) })
  const darUnaVez = useUnSoloEnvio(() => paso.mutateAsync())
  return (
    <>
      <Button size="sm" disabled={paso.isPending} onClick={() => setConfirmando(true)}>
        {etiqueta}
      </Button>
      <ConfirmDialog
        open={confirmando}
        title={titulo}
        description={descripcion}
        confirmLabel={etiqueta}
        isPending={paso.isPending}
        onCancel={() => setConfirmando(false)}
        onConfirm={() => void darUnaVez(undefined)}
      />
    </>
  )
}

/** El artista sin dirección de devolución ni punto de entrega la escribe para dársela al comprador. */
function DireccionDeDevolucion({ claim }: { claim: Claim }) {
  const [direccion, setDireccion] = useState('')
  const [error, setError] = useState<string>()
  const guardar = useMutation({
    mutationFn: () => setReturnAddress(claim.id, direccion.trim()),
    ...useAlTerminar('Le dimos la dirección al comprador.'),
  })
  const guardarUnaVez = useUnSoloEnvio(() => guardar.mutateAsync())
  const enviar = (e: FormEvent) => {
    e.preventDefault()
    if (!direccion.trim()) {
      setError('Escribe la dirección de devolución.')
      return
    }
    setError(undefined)
    void guardarUnaVez(undefined)
  }
  const id = `devolucion-${claim.id}`
  return (
    <form onSubmit={enviar} noValidate aria-label={TEXTOS_RECLAMO.direccionDeDevolucion} className="flex flex-wrap items-end gap-2">
      <FormField id={id} label={`${TEXTOS_RECLAMO.direccionDeDevolucion}: a dónde te la devuelven`} error={error} className="min-w-64 flex-1">
        <Input id={id} value={direccion} maxLength={LARGO.direccionDeDevolucion} onChange={(e) => setDireccion(e.target.value)} />
      </FormField>
      <Button type="submit" size="sm" disabled={guardar.isPending}>
        {guardar.isPending ? 'Guardando…' : 'Dársela al comprador'}
      </Button>
    </form>
  )
}

/** La versión del artista para la administración: texto, hasta 3 fotos o los dos. El comprador no la ve. */
function TuVersion({ claim }: { claim: Claim }) {
  const [abierta, setAbierta] = useState(false)
  const [texto, setTexto] = useState(claim.artist_response ?? '')
  const [fotos, setFotos] = useState<File[]>([])
  const [error, setError] = useState<{ texto?: string; fotos?: string }>({})
  const responder = useMutation({
    mutationFn: () => respondClaim(claim.id, { response: texto.trim(), photos: fotos }),
    ...useAlTerminar('Le pasamos tu versión a la administración.', () => setAbierta(false)),
  })
  const responderUnaVez = useUnSoloEnvio(() => responder.mutateAsync())
  const yaRespondio = Boolean(claim.artist_responded_at)

  if (!abierta) {
    return (
      <div className="space-y-2">
        {yaRespondio && (
          <div className="space-y-1">
            <p className="text-text-secondary">Tu versión{claim.artist_response ? `: ${claim.artist_response}` : ''}</p>
            <FotosDelReclamo fotos={claim.artist_photos} nombre="Tus fotos" />
          </div>
        )}
        <Button size="sm" variant="outline" onClick={() => setAbierta(true)}>
          {yaRespondio ? 'Cambiar tu versión' : 'Contar tu versión'}
        </Button>
      </div>
    )
  }

  const enviar = (e: FormEvent) => {
    e.preventDefault()
    const nuevo: { texto?: string; fotos?: string } = {}
    if (!texto.trim() && fotos.length === 0) nuevo.texto = 'Escribe tu versión o adjunta una foto.'
    const errorFotos = errorDeFotos(fotos, MAX_FOTOS)
    if (errorFotos) nuevo.fotos = errorFotos
    setError(nuevo)
    if (!nuevo.texto && !nuevo.fotos) void responderUnaVez(undefined)
  }
  const id = `version-${claim.id}`
  return (
    <form onSubmit={enviar} noValidate aria-label="Tu versión para la administración" className="space-y-3 rounded-input border border-border p-3">
      <FormField
        id={`${id}-texto`}
        label="Tu versión"
        error={error.texto}
        hint="Por ejemplo, la guía de entrega o cómo la empacaste. Solo la ve la administración; si ya la contaste, la reemplaza."
      >
        <Textarea id={`${id}-texto`} rows={3} value={texto} maxLength={LARGO.descripcionReclamo} onChange={(e) => setTexto(e.target.value)} />
      </FormField>
      {(claim.artist_photos ?? []).length > 0 && (
        <div className="space-y-1">
          <FotosDelReclamo fotos={claim.artist_photos} nombre="Tus fotos" />
          <p className="text-[13px] text-text-secondary">Si adjuntas fotos nuevas, reemplazan a estas.</p>
        </div>
      )}
      <FormField id={`${id}-fotos`} label={`Fotos (opcional, hasta ${MAX_FOTOS})`} error={error.fotos}>
        <Input id={`${id}-fotos`} type="file" multiple accept={IMAGEN.accept} onChange={(e) => setFotos(Array.from(e.target.files ?? []))} />
      </FormField>
      <div className="flex gap-2">
        <Button type="submit" size="sm" disabled={responder.isPending}>
          {responder.isPending ? 'Enviando…' : 'Enviar a la administración'}
        </Button>
        <Button type="button" size="sm" variant="outline" disabled={responder.isPending} onClick={() => setAbierta(false)}>
          Cancelar
        </Button>
      </div>
    </form>
  )
}

function enQueVa(claim: Claim): string {
  if (claim.status === 'RECHAZADO') return 'La administración lo resolvió a tu favor: tu pago de esta venta sigue su curso.'
  if (claim.reason === 'CANCELAR') return 'Se canceló el pedido: no lo despaches. La obra vuelve a estar disponible.'
  if (claim.reason === 'RETRACTO' && claim.returned_at) return 'Confirmaste que recibiste la obra. La obra vuelve a estar disponible.'
  return 'Se resolvió a favor del comprador: le devolvemos su dinero y tu pago de esta venta se anuló.'
}

/** El reclamo de una venta como lo ve el artista: lo que reportó el comprador y lo que le toca hacer. */
export function ReclamoDelVendedor({ envio }: { envio: Shipment }) {
  const claim = envio.claim
  if (!claim) return null
  const estado = ESTADO_DEL_RECLAMO[claim.status]
  const abierto = claim.status === 'ABIERTO'
  return (
    <section aria-label="Reclamo del comprador" className="space-y-2 rounded-input bg-bg-subtle p-3">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <p className="font-medium text-text-primary">El comprador reportó: {claim.reason_display}</p>
        <span className={`rounded-tag px-2.5 py-0.5 text-[11px] font-medium ${estado.color}`}>{claim.status_display}</span>
      </div>
      {claim.description && <p className="whitespace-pre-line text-text-secondary">{claim.description}</p>}
      <FotosDelReclamo fotos={claim.photos} nombre="Fotos del comprador" />

      {abierto && claim.reason === 'CANCELAR' && (
        <>
          <p className="text-text-primary">
            Pidió cancelar antes del despacho: no lo despaches todavía. Si aceptas, la obra vuelve a estar disponible; si
            no, decide la administración.
          </p>
          <PasoConfirmado
            etiqueta={TEXTOS_RECLAMO.aceptarCancelacion}
            titulo="¿Aceptas cancelar el pedido?"
            descripcion="El pedido no sale, la obra vuelve a estar disponible y al comprador se le devuelve su dinero."
            hecho="Cancelamos el pedido y le avisamos al comprador."
            accion={() => acceptCancel(claim.id)}
          />
        </>
      )}
      {abierto && claim.reason === 'RETRACTO' && (
        claim.return_address ? (
          <>
            <p className="text-text-primary">
              Ejerció el derecho de retracto: te devuelve la obra a {claim.return_address}. Cuando la recibas, márcalo.
            </p>
            <PasoConfirmado
              etiqueta={TEXTOS_RECLAMO.recibiLaDevolucion}
              titulo="¿Ya tienes la obra de vuelta?"
              descripcion="Confírmalo solo si te llegó. La obra vuelve a estar disponible y al comprador se le devuelve su dinero."
              hecho="Registramos la devolución."
              accion={() => confirmReturnReceived(claim.id)}
            />
          </>
        ) : (
          <>
            <p className="text-text-primary">Ejerció el derecho de retracto: escribe a dónde te devuelve la obra.</p>
            <DireccionDeDevolucion claim={claim} />
          </>
        )
      )}
      {abierto && claim.reason !== 'CANCELAR' && claim.reason !== 'RETRACTO' && (
        <p className="text-text-primary">La administración lo revisa. Mientras tanto, tu pago de esta venta queda retenido.</p>
      )}
      {abierto && claim.reason !== 'CANCELAR' && <TuVersion claim={claim} />}
      {!abierto && <p className="text-text-primary">{enQueVa(claim)}</p>}
      {claim.decision_note && <p className="text-text-secondary">Razón: {claim.decision_note}</p>}
    </section>
  )
}
