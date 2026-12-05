import { useState, type FormEvent } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { MessageSquareWarning } from 'lucide-react'
import { toast } from 'sonner'

import { getAdminClaim, getAdminClaims, registerRefund, requestRefundAccount, resolveClaim } from '@/api/claims.api'
import { AdminPageHeader } from '@/components/admin/admin-page-header'
import { FiltroSegmentado, type OpcionFiltro } from '@/components/admin/filtro-segmentado'
import { FormField } from '@/components/forms'
import { ESTADO_DEL_RECLAMO } from '@/components/reclamos/estado'
import { FotosDelReclamo } from '@/components/reclamos/fotos'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Select } from '@/components/ui/select'
import { Skeleton } from '@/components/ui/skeleton'
import { Textarea } from '@/components/ui/textarea'
import { LARGO } from '@/constants/limites'
import { TEXTOS_ENTREGA } from '@/constants/textos-entrega'
import { TEXTOS_RECLAMO } from '@/constants/textos-reclamo'
import { useUnSoloEnvio } from '@/hooks/useUnSoloEnvio'
import type { AdminClaim, AdminClaimDetail, ClaimStatus, RefundAccount, RefundMethod, ResolveClaimInput } from '@/types'
import { formatCurrency } from '@/utils'
import { getApiErrorMessage } from '@/utils/apiError'
import { dia } from '@/utils/entrega'

const FILTROS: OpcionFiltro<ClaimStatus | ''>[] = [
  { valor: 'ABIERTO', etiqueta: ESTADO_DEL_RECLAMO.ABIERTO.plural },
  { valor: 'POR_REEMBOLSAR', etiqueta: ESTADO_DEL_RECLAMO.POR_REEMBOLSAR.plural },
  { valor: 'REEMBOLSADO', etiqueta: ESTADO_DEL_RECLAMO.REEMBOLSADO.plural },
  { valor: 'RECHAZADO', etiqueta: ESTADO_DEL_RECLAMO.RECHAZADO.plural },
  { valor: '', etiqueta: 'Todos' },
]

const MEDIOS: { valor: RefundMethod; etiqueta: string }[] = [
  { valor: 'WOMPI', etiqueta: 'Por Wompi, al mismo medio de pago' },
  { valor: 'TRANSFERENCIA', etiqueta: 'Por transferencia' },
]

const DOCUMENTOS: Record<RefundAccount['document_type'], string> = { CC: 'C.C.', CE: 'C.E.', NIT: 'NIT', PASAPORTE: 'Pasaporte' }

/** Los 30 días de la Ley 1480 para reembolsar un retracto, contados desde que se pidió. */
function plazoDelRetracto(dias: number): string {
  if (dias > 1) return `Quedan ${dias} días para reembolsar.`
  if (dias === 1) return 'Queda 1 día para reembolsar.'
  if (dias === 0) return 'Hoy es el último día para reembolsar.'
  return `El plazo para reembolsar venció hace ${-dias} ${dias === -1 ? 'día' : 'días'}.`
}

function useAlTerminar(id: string, mensaje: string) {
  const queryClient = useQueryClient()
  return {
    onSuccess: async () => {
      await Promise.all([
        queryClient.invalidateQueries({ queryKey: ['admin-claims'] }),
        queryClient.invalidateQueries({ queryKey: ['admin-claim', id] }),
      ])
      toast.success(mensaje)
    },
    onError: (error: unknown) => toast.error(getApiErrorMessage(error)),
  }
}

/** La decisión: a favor de quién, la razón (les llega a los dos) y, a favor del comprador, cómo se reembolsa. */
function Resolver({ claim }: { claim: AdminClaimDetail }) {
  const [decision, setDecision] = useState<ResolveClaimInput['decision'] | ''>('')
  const [razon, setRazon] = useState('')
  const [medio, setMedio] = useState<RefundMethod>('WOMPI')
  const [referencia, setReferencia] = useState('')
  const [errores, setErrores] = useState<Record<string, string>>({})
  const resolver = useMutation({
    mutationFn: () => {
      const datos: ResolveClaimInput = { decision: decision as ResolveClaimInput['decision'], note: razon.trim() }
      if (decision === 'COMPRADOR') Object.assign(datos, { refund_method: medio, refund_reference: referencia.trim() })
      return resolveClaim(claim.id, datos)
    },
    ...useAlTerminar(claim.id, 'Les avisamos la decisión a los dos.'),
  })
  const resolverUnaVez = useUnSoloEnvio(() => resolver.mutateAsync())

  const enviar = (e: FormEvent) => {
    e.preventDefault()
    // Los mensajes de ResolveClaimSerializer
    const nuevos: Record<string, string> = {}
    if (!decision) nuevos.decision = 'Elige a favor de quién.'
    if (!razon.trim()) nuevos.razon = 'Escribe la razón de la decisión.'
    if (decision === 'COMPRADOR' && medio === 'WOMPI' && !referencia.trim()) {
      nuevos.referencia = 'Escribe la referencia del reembolso en Wompi.'
    }
    setErrores(nuevos)
    if (Object.keys(nuevos).length === 0) void resolverUnaVez(undefined)
  }

  const id = `resolver-${claim.id}`
  return (
    <form onSubmit={enviar} noValidate aria-label="Decidir el reclamo" className="space-y-3 rounded-input border border-border p-3">
      <fieldset>
        <legend className="mb-1 text-sm font-medium text-text-primary">Decisión</legend>
        <div className="flex flex-wrap gap-4 text-sm">
          {(
            [
              ['COMPRADOR', 'A favor del comprador'],
              ['ARTISTA', 'A favor del artista'],
            ] as const
          ).map(([valor, etiqueta]) => (
            <label key={valor} className="flex items-center gap-2 text-text-primary">
              <input
                type="radio"
                name={`${id}-decision`}
                checked={decision === valor}
                onChange={() => setDecision(valor)}
                className="h-4 w-4 text-azul focus:ring-azul"
              />
              {etiqueta}
            </label>
          ))}
        </div>
        {errores.decision && <p className="mt-1 text-xs text-error">{errores.decision}</p>}
      </fieldset>
      <FormField id={`${id}-razon`} label="Razón" error={errores.razon} hint="Les llega al comprador y al artista.">
        <Textarea id={`${id}-razon`} rows={2} value={razon} maxLength={LARGO.razonDeLaDecision} onChange={(e) => setRazon(e.target.value)} />
      </FormField>
      {decision === 'COMPRADOR' && (
        <div className="grid gap-3 sm:grid-cols-2">
          <FormField id={`${id}-medio`} label="Cómo se reembolsa">
            <Select id={`${id}-medio`} value={medio} onChange={(e) => setMedio(e.target.value as RefundMethod)}>
              {MEDIOS.map((m) => (
                <option key={m.valor} value={m.valor}>
                  {m.etiqueta}
                </option>
              ))}
            </Select>
          </FormField>
          {medio === 'WOMPI' ? (
            <FormField id={`${id}-referencia`} label="Referencia del reembolso en Wompi" error={errores.referencia}>
              <Input id={`${id}-referencia`} value={referencia} maxLength={LARGO.referenciaReembolso} onChange={(e) => setReferencia(e.target.value)} />
            </FormField>
          ) : (
            <p className="self-end text-[13px] text-text-secondary">
              Le pedimos al comprador la cuenta; registras la transferencia cuando la hagas.
            </p>
          )}
        </div>
      )}
      <Button type="submit" size="sm" disabled={resolver.isPending}>
        {resolver.isPending ? 'Guardando…' : 'Guardar la decisión'}
      </Button>
    </form>
  )
}

/** Un reembolso por hacer: pedir la cuenta, si el medio de pago no lo permite, y registrarlo con su referencia. */
function Reembolsar({ claim }: { claim: AdminClaimDetail }) {
  const [medio, setMedio] = useState<RefundMethod>(claim.refund_method || 'WOMPI')
  const [referencia, setReferencia] = useState('')
  const [error, setError] = useState<string>()
  const pedir = useMutation({
    mutationFn: () => requestRefundAccount(claim.id),
    ...useAlTerminar(claim.id, 'Le pedimos la cuenta al comprador.'),
  })
  const registrar = useMutation({
    mutationFn: () => registerRefund(claim.id, { refund_method: medio, refund_reference: referencia.trim() }),
    ...useAlTerminar(claim.id, 'Registramos el reembolso y le avisamos al comprador.'),
  })
  const pedirUnaVez = useUnSoloEnvio(() => pedir.mutateAsync())
  const registrarUnaVez = useUnSoloEnvio(() => registrar.mutateAsync())
  const esperaLaCuenta = medio === 'TRANSFERENCIA' && !claim.refund_account

  const enviar = (e: FormEvent) => {
    e.preventDefault()
    if (!referencia.trim()) {
      setError('Escribe la referencia del reembolso.')
      return
    }
    setError(undefined)
    void registrarUnaVez(undefined)
  }

  const id = `reembolso-${claim.id}`
  return (
    <div className="space-y-3 rounded-input border border-border p-3">
      <p className="text-sm font-medium text-text-primary">Reembolsar {formatCurrency(claim.amount)} al comprador</p>
      {claim.refund_method !== 'TRANSFERENCIA' && (
        <div className="flex flex-wrap items-center gap-2 text-[13px] text-text-secondary">
          ¿El medio de pago no permite devolverlo por Wompi?
          <Button size="sm" variant="outline" disabled={pedir.isPending} onClick={() => void pedirUnaVez(undefined)}>
            {pedir.isPending ? 'Pidiendo…' : 'Pedirle la cuenta al comprador'}
          </Button>
        </div>
      )}
      {esperaLaCuenta && <p className="text-[13px] text-oro">El comprador todavía no escribe la cuenta.</p>}
      <form onSubmit={enviar} noValidate aria-label="Registrar el reembolso" className="grid gap-3 sm:grid-cols-[1fr_1fr_auto] sm:items-end">
        <FormField id={`${id}-medio`} label="Cómo se reembolsó">
          <Select id={`${id}-medio`} value={medio} onChange={(e) => setMedio(e.target.value as RefundMethod)}>
            {MEDIOS.map((m) => (
              <option key={m.valor} value={m.valor}>
                {m.etiqueta}
              </option>
            ))}
          </Select>
        </FormField>
        <FormField id={`${id}-referencia`} label="Referencia del reembolso" error={error}>
          <Input id={`${id}-referencia`} value={referencia} maxLength={LARGO.referenciaReembolso} onChange={(e) => setReferencia(e.target.value)} />
        </FormField>
        <Button type="submit" size="sm" disabled={registrar.isPending || esperaLaCuenta}>
          {registrar.isPending ? 'Guardando…' : 'Registrar el reembolso'}
        </Button>
      </form>
    </div>
  )
}

function Cuenta({ cuenta }: { cuenta: RefundAccount }) {
  const destino =
    cuenta.method === 'NEQUI'
      ? `Nequi ${cuenta.nequi_phone}`
      : `${cuenta.bank_name} · ${cuenta.account_type === 'AHORROS' ? 'Ahorros' : 'Corriente'} ${cuenta.account_number}`
  return (
    <p>
      <span className="font-medium text-text-primary">{TEXTOS_RECLAMO.cuentaDelReembolso}:</span> {cuenta.holder_name}
      {cuenta.document_number && ` · ${DOCUMENTOS[cuenta.document_type]} ${cuenta.document_number}`} · {destino}
    </p>
  )
}

/** Todo lo del reclamo: las dos partes, el envío, lo que dice cada uno y lo que falta hacer. */
function Detalle({ id }: { id: string }) {
  const { data: claim } = useQuery({ queryKey: ['admin-claim', id], queryFn: () => getAdminClaim(id) })
  if (!claim) return <Skeleton className="h-40 w-full" />
  const envio = claim.shipment
  const porEnvio = envio.method === 'ENVIO'
  return (
    <div className="space-y-3 border-t border-border pt-3 text-sm text-text-secondary">
      <p>
        <span className="font-medium text-text-primary">Comprador:</span> {claim.buyer_name} · {claim.buyer_email}
        <br />
        <span className="font-medium text-text-primary">Artista:</span> {claim.artist_name} · {claim.artist_email || 'cuenta eliminada'}
      </p>
      <p>
        {porEnvio ? TEXTOS_ENTREGA.envioTransportadora : TEXTOS_ENTREGA.recogerEnPersona}
        {porEnvio && ` a ${envio.recipient_name}, ${envio.address_line}, ${envio.municipality_name}`}
        {envio.carrier && ` · ${envio.carrier_display} · guía ${envio.tracking_number}`}
        {envio.delivered_at && ` · entregada el ${dia(envio.delivered_at)}`}
      </p>
      <div className="space-y-1">
        <p className="font-medium text-text-primary">Lo que dice el comprador</p>
        <p className="whitespace-pre-line">{claim.description || 'Sin explicación (no la necesita).'}</p>
        <FotosDelReclamo fotos={claim.photos} nombre="Fotos del comprador" />
      </div>
      {claim.reason !== 'CANCELAR' && (
        <div className="space-y-1">
          <p className="font-medium text-text-primary">La versión del artista</p>
          <p className="whitespace-pre-line">{claim.artist_responded_at ? claim.artist_response || 'Solo fotos.' : 'Todavía no responde.'}</p>
          <FotosDelReclamo fotos={claim.artist_photos} nombre="Fotos del artista" />
        </div>
      )}
      {claim.reason === 'RETRACTO' && (
        <p>
          <span className="font-medium text-text-primary">{TEXTOS_RECLAMO.direccionDeDevolucion}:</span>{' '}
          {claim.return_address || 'el artista todavía no la escribe'}
          {claim.returned_at && ` · el artista la recibió el ${dia(claim.returned_at)}`}
        </p>
      )}
      {claim.decision_note && (
        <p>
          <span className="font-medium text-text-primary">Razón de la decisión:</span> {claim.decision_note}
        </p>
      )}
      {claim.refund_account && <Cuenta cuenta={claim.refund_account} />}
      {claim.status === 'REEMBOLSADO' && (
        <p>
          Reembolsado {claim.refund_method === 'WOMPI' ? 'por Wompi' : 'por transferencia'} · referencia {claim.refund_reference}
        </p>
      )}
      {claim.status === 'ABIERTO' && <Resolver claim={claim} />}
      {/* Con la llave del medio: al pedirle la cuenta al comprador el backend lo cambia a transferencia, y el formulario
          vuelve a empezar con ese medio */}
      {claim.status === 'POR_REEMBOLSAR' && <Reembolsar key={claim.refund_method} claim={claim} />}
    </div>
  )
}

function Fila({ claim }: { claim: AdminClaim }) {
  const [abierta, setAbierta] = useState(false)
  const estado = ESTADO_DEL_RECLAMO[claim.status]
  return (
    <li className="flex flex-col gap-3 rounded-card border border-border bg-bg-card p-4">
      <div className="flex flex-col gap-2 sm:flex-row sm:items-start sm:justify-between">
        <div className="min-w-0 text-sm">
          <p className="font-medium text-text-primary">
            Orden #{claim.order_id.slice(0, 8).toUpperCase()} · {claim.reason_display}
          </p>
          <p className="text-text-secondary">
            {claim.buyer_name} → {claim.artist_name} · {dia(claim.created_at)} · {formatCurrency(claim.amount)}
          </p>
          {claim.refund_days_left !== null && <p className="font-medium text-oro">{plazoDelRetracto(claim.refund_days_left)}</p>}
          {claim.status === 'ABIERTO' && claim.artist_responded_at && <p className="text-text-secondary">El artista respondió.</p>}
        </div>
        <div className="flex items-center gap-3 sm:flex-col sm:items-end">
          <span className={`rounded-tag px-2.5 py-0.5 text-[11px] font-medium ${estado.color}`}>{claim.status_display}</span>
          <Button size="sm" variant="outline" aria-expanded={abierta} onClick={() => setAbierta((a) => !a)}>
            {abierta ? 'Cerrar' : 'Ver el reclamo'}
          </Button>
        </div>
      </div>
      {abierta && <Detalle id={claim.id} />}
    </li>
  )
}

/** «Reclamos» (V-0037, F, RF46): lo que reportan los compradores, la versión del artista, la decisión y el reembolso. */
export default function AdminClaimsPage() {
  const [filtro, setFiltro] = useState<ClaimStatus | ''>('ABIERTO')
  const { data, isLoading } = useQuery({
    queryKey: ['admin-claims', filtro],
    queryFn: () => getAdminClaims(filtro || undefined),
  })
  return (
    <>
      <AdminPageHeader
        title={TEXTOS_RECLAMO.reclamos}
        subtitle="Problemas con los pedidos, cancelaciones y retractos: decide con la razón y registra el reembolso"
      />
      <div className="flex flex-col gap-5">
        <FiltroSegmentado etiqueta="Estado" opciones={FILTROS} valor={filtro} onChange={setFiltro} />
        {isLoading || !data ? (
          <Skeleton className="h-40 w-full" />
        ) : data.results.length === 0 ? (
          <div className="flex flex-col items-center gap-3 py-16 text-text-muted">
            <MessageSquareWarning size={40} className="opacity-30" aria-hidden />
            <p className="text-sm">No hay reclamos en esta lista.</p>
          </div>
        ) : (
          <ul className="flex flex-col gap-3" aria-label={TEXTOS_RECLAMO.reclamos}>
            {data.results.map((claim) => (
              <Fila key={claim.id} claim={claim} />
            ))}
          </ul>
        )}
      </div>
    </>
  )
}
