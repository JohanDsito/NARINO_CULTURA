import { useState, type FormEvent } from 'react'
import { useMutation, useQueryClient } from '@tanstack/react-query'
import { toast } from 'sonner'

import { confirmWithCode, markReady, markShipped } from '@/api/shipping.api'
import { FormField } from '@/components/forms'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { ReclamoDelVendedor } from '@/components/reclamos/reclamo-del-vendedor'
import { Select } from '@/components/ui/select'
import { CARRIERS, shipmentStatus } from '@/constants/labels'
import { LARGO } from '@/constants/limites'
import { TEXTOS_ENTREGA } from '@/constants/textos-entrega'
import type { Carrier, Sale, Shipment } from '@/types'
import { formatCurrency } from '@/utils'
import { getApiErrorMessage } from '@/utils/apiError'
import { IMAGEN, errorDeArchivo } from '@/utils/archivos'
import { dia } from '@/utils/entrega'

function useAlTerminar(mensaje: string) {
  const queryClient = useQueryClient()
  return {
    onSuccess: async () => {
      await queryClient.invalidateQueries({ queryKey: ['artist-sales'] })
      toast.success(mensaje)
    },
    onError: (error: unknown) => toast.error(getApiErrorMessage(error)),
  }
}

/** «Marcar como enviada»: transportadora, guía y, si quiere, el enlace de seguimiento y la foto del comprobante. */
function MarcarEnviada({ envio, alCerrar }: { envio: Shipment; alCerrar: () => void }) {
  const [carrier, setCarrier] = useState<Carrier | ''>('')
  const [guia, setGuia] = useState('')
  const [enlace, setEnlace] = useState('')
  const [foto, setFoto] = useState<File | null>(null)
  const [errores, setErrores] = useState<Record<string, string>>({})
  const marcar = useMutation({
    mutationFn: () =>
      markShipped(envio.id, { carrier: carrier as Carrier, tracking_number: guia.trim(), tracking_url: enlace.trim(), proof_image: foto }),
    ...useAlTerminar('Le avisamos al comprador que su obra va en camino.'),
  })

  const enviar = (e: FormEvent) => {
    e.preventDefault()
    // Los mismos mensajes de MarkShippedSerializer
    const nuevos: Record<string, string> = {}
    if (!carrier) nuevos.carrier = 'Elige la transportadora.'
    if (!guia.trim()) nuevos.guia = 'Escribe el número de guía.'
    if (enlace.trim() && !/^https?:\/\//i.test(enlace.trim())) nuevos.enlace = 'Escribe un enlace que empiece por http:// o https://.'
    const errorFoto = foto ? errorDeArchivo(foto, [IMAGEN]) : null
    if (errorFoto) nuevos.foto = errorFoto
    setErrores(nuevos)
    if (Object.keys(nuevos).length === 0) marcar.mutate()
  }

  const id = `envio-${envio.id}`
  return (
    <form onSubmit={enviar} noValidate aria-label={TEXTOS_ENTREGA.marcarEnviada} className="grid gap-3 sm:grid-cols-2">
      <FormField id={`${id}-transportadora`} label="Transportadora" error={errores.carrier}>
        <Select id={`${id}-transportadora`} value={carrier} onChange={(e) => setCarrier(e.target.value as Carrier)}>
          <option value="">Elige una</option>
          {CARRIERS.map((c) => (
            <option key={c.value} value={c.value}>
              {c.label}
            </option>
          ))}
        </Select>
      </FormField>
      <FormField id={`${id}-guia`} label="Número de guía" error={errores.guia}>
        <Input id={`${id}-guia`} value={guia} maxLength={LARGO.numeroDeGuia} onChange={(e) => setGuia(e.target.value)} />
      </FormField>
      <FormField id={`${id}-enlace`} label="Enlace de seguimiento (opcional)" error={errores.enlace}>
        <Input id={`${id}-enlace`} type="url" value={enlace} maxLength={LARGO.enlace} onChange={(e) => setEnlace(e.target.value)} />
      </FormField>
      <FormField id={`${id}-foto`} label="Foto de la guía (opcional)" error={errores.foto} hint="Sirve de prueba si el envío se pierde.">
        <Input id={`${id}-foto`} type="file" accept={IMAGEN.accept} onChange={(e) => setFoto(e.target.files?.[0] ?? null)} />
      </FormField>
      <div className="flex gap-2 sm:col-span-2">
        <Button type="submit" size="sm" disabled={marcar.isPending}>
          {marcar.isPending ? 'Guardando…' : TEXTOS_ENTREGA.marcarEnviada}
        </Button>
        <Button type="button" size="sm" variant="outline" onClick={alCerrar}>
          Cancelar
        </Button>
      </div>
    </form>
  )
}

/** «Confirmar entrega»: el código de 6 caracteres que el comprador muestra al recoger. */
function ConfirmarConCodigo({ envio }: { envio: Shipment }) {
  const [codigo, setCodigo] = useState('')
  const [error, setError] = useState<string>()
  const confirmar = useMutation({
    mutationFn: () => confirmWithCode(envio.id, codigo.trim()),
    ...useAlTerminar('Listo: registramos la entrega.'),
  })
  const id = `codigo-${envio.id}`
  return (
    <form
      noValidate
      aria-label={TEXTOS_ENTREGA.confirmarEntrega}
      onSubmit={(e) => {
        e.preventDefault()
        if (!codigo.trim()) {
          setError('Escribe el código de entrega.')
          return
        }
        setError(undefined)
        confirmar.mutate()
      }}
    >
      {/* La etiqueta arriba; el código y el botón juntos debajo */}
      <FormField id={id} label={`${TEXTOS_ENTREGA.codigoDeEntrega} que te muestra el comprador`} error={error}>
        <div className="flex flex-wrap items-center gap-2">
          <Input
            id={id}
            value={codigo}
            maxLength={6}
            autoComplete="off"
            className="w-40 font-mono uppercase tracking-widest"
            onChange={(e) => setCodigo(e.target.value.toUpperCase())}
          />
          <Button type="submit" size="sm" disabled={confirmar.isPending}>
            {confirmar.isPending ? 'Confirmando…' : TEXTOS_ENTREGA.confirmarEntrega}
          </Button>
        </div>
      </FormField>
    </form>
  )
}

/** Lo que el artista tiene que entregar de una venta: a quién y a dónde, el plazo y el paso que sigue. */
export function EnvioDelVendedor({ sale }: { sale: Sale & { shipment: Shipment } }) {
  const envio = sale.shipment
  const [marcando, setMarcando] = useState(false)
  const lista = useMutation({
    mutationFn: () => markReady(envio.id),
    ...useAlTerminar('Le avisamos al comprador que puede recoger su obra.'),
  })
  const estado = shipmentStatus(envio.status)
  const porEnvio = envio.method === 'ENVIO'
  const porDespachar = envio.status === 'POR_DESPACHAR'
  // Ley 1581: cerrada la venta, el backend ya no manda el teléfono ni la dirección
  const cerrada = envio.recipient_phone === null

  return (
    <li className="space-y-3 rounded-card border border-border bg-bg-card p-4 text-sm">
      <div className="flex flex-wrap items-start justify-between gap-2">
        <div className="min-w-0">
          <p className="font-medium text-text-primary">
            Orden #{sale.id.slice(0, 8).toUpperCase()} · {sale.items.map((i) => i.artwork_title || 'Obra').join(', ')}
          </p>
          <p className="text-text-secondary">
            {porEnvio ? TEXTOS_ENTREGA.envioTransportadora : TEXTOS_ENTREGA.recogerEnPersona}
            {Number(envio.cost) > 0 && ` · el comprador pagó ${formatCurrency(envio.cost)} de envío`}
          </p>
        </div>
        <span className={`rounded-tag px-2.5 py-0.5 text-[11px] font-medium ${estado.color}`}>{estado.label}</span>
      </div>

      {porEnvio && !cerrada && (
        <div className="rounded-input bg-bg-subtle p-3 text-text-primary">
          <p>
            {envio.recipient_name} · {envio.recipient_phone}
          </p>
          <p>
            {envio.address_line}
            {envio.neighborhood && `, ${envio.neighborhood}`} · {envio.municipality_name}, {envio.department_name}
          </p>
          {envio.instructions && <p className="text-text-secondary">{envio.instructions}</p>}
        </div>
      )}
      {!porEnvio && !cerrada && (
        <p className="text-text-secondary">
          El comprador la recoge en {envio.pickup_address}
        </p>
      )}
      {cerrada && (
        <p className="text-text-secondary">
          {porEnvio && `Para ${envio.recipient_name}, ${envio.municipality_name}. `}
          Por la protección de datos personales ya no mostramos el teléfono ni la dirección de quien recibió.
        </p>
      )}

      {porDespachar && envio.dispatch_due_date && (
        <p className="font-medium text-oro">
          {porEnvio ? 'Despáchala' : 'Tenla lista'} a más tardar el {dia(envio.dispatch_due_date)}.
        </p>
      )}
      {envio.carrier && (
        <p className="text-text-secondary">
          {envio.carrier_display} · guía {envio.tracking_number}
        </p>
      )}

      {porDespachar && porEnvio && (marcando ? (
        <MarcarEnviada envio={envio} alCerrar={() => setMarcando(false)} />
      ) : (
        <Button size="sm" onClick={() => setMarcando(true)}>
          {TEXTOS_ENTREGA.marcarEnviada}
        </Button>
      ))}
      {porDespachar && !porEnvio && (
        <Button size="sm" disabled={lista.isPending} onClick={() => lista.mutate()}>
          {lista.isPending ? 'Guardando…' : `Marcar como «${TEXTOS_ENTREGA.listaParaRecoger}»`}
        </Button>
      )}
      {envio.status === 'LISTO_PARA_RECOGER' && <ConfirmarConCodigo envio={envio} />}
      <ReclamoDelVendedor envio={envio} />
    </li>
  )
}
