import { TEXTOS_ENTREGA } from '@/constants/textos-entrega'
import { ZONE_LABELS } from '@/constants/labels'
import type { DeliveryMethod, DeliveryOption, QuoteGroup } from '@/types'
import { formatCurrency } from '@/utils'

function Opcion({ opcion, nombre, checked, disabled, dePrueba, onChange }: {
  opcion: DeliveryOption
  nombre: string
  checked: boolean
  disabled: boolean
  dePrueba: boolean
  onChange: () => void
}) {
  const envio = opcion.method === 'ENVIO'
  const costo = opcion.cost === null ? null : Number(opcion.cost) === 0 ? TEXTOS_ENTREGA.gratis : formatCurrency(opcion.cost)
  const ayuda = !opcion.available
    ? opcion.reason
    : envio
      ? ZONE_LABELS[opcion.zone]
      : dePrueba
        ? null
        : 'Te decimos dónde y cuándo apenas pagues.'
  return (
    <label
      className={`flex items-start gap-3 rounded-btn border p-3 ${opcion.available ? 'cursor-pointer border-border' : 'border-border/60 opacity-60'}`}
    >
      <input
        type="radio"
        name={nombre}
        className="mt-1 h-4 w-4 text-azul focus:ring-azul"
        checked={checked}
        disabled={disabled || !opcion.available}
        onChange={onChange}
      />
      <span className="flex-1 text-sm">
        <span className="flex justify-between gap-2 font-medium text-text-primary">
          {envio ? TEXTOS_ENTREGA.envioTransportadora : TEXTOS_ENTREGA.recogerEnPersona}
          {opcion.available && costo && <span>{costo}</span>}
        </span>
        {ayuda && <span className="block text-[13px] text-text-secondary">{ayuda}</span>}
      </span>
    </label>
  )
}

/** Las formas de entrega de las obras de un artista, para elegir una. */
export function EntregaDeArtista({
  grupo,
  metodo,
  disabled = false,
  onChange,
}: {
  grupo: QuoteGroup
  metodo: DeliveryMethod | null
  disabled?: boolean
  onChange: (metodo: DeliveryMethod) => void
}) {
  return (
    <fieldset className="space-y-3 rounded-card border border-border bg-bg-card p-4">
      <legend className="sr-only">Entrega de las obras de {grupo.artist_name}</legend>
      <div>
        <p className="font-medium text-text-primary">{grupo.artist_name}</p>
        <p className="text-[13px] text-text-secondary">
          {grupo.items.map((i) => i.title).join(', ')}
          {!grupo.pilot_test &&
            grupo.dispatch_days !== null &&
            ` · despacha en hasta ${grupo.dispatch_days} ${grupo.dispatch_days === 1 ? 'día hábil' : 'días hábiles'} después del pago`}
        </p>
        {/* V-0037 (I): la obra de prueba del piloto no se entrega: ni plazo ni dónde recogerla */}
        {grupo.pilot_test && <p className="text-[13px] text-text-secondary">{TEXTOS_ENTREGA.obraDePrueba}</p>}
      </div>
      {grupo.options.map((opcion) => (
        <Opcion
          key={opcion.method}
          opcion={opcion}
          nombre={`entrega-${grupo.artist_id}`}
          checked={metodo === opcion.method}
          disabled={disabled}
          dePrueba={grupo.pilot_test}
          onChange={() => onChange(opcion.method)}
        />
      ))}
    </fieldset>
  )
}
