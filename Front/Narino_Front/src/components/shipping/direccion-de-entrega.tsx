import { useState } from 'react'
import { Link } from 'react-router-dom'

import { AddressForm } from '@/components/shipping/address-form'
import { Select } from '@/components/ui/select'
import { ROUTES } from '@/constants/routes'
import { TEXTOS_ENTREGA } from '@/constants/textos-entrega'
import type { Address } from '@/types'
import { lugarDe } from '@/utils/entrega'

/** A dónde enviar: una de «Mis direcciones», o una nueva ahí mismo. La usan el carrito y la orden por pagar. */
export function DireccionDeEntrega({
  direcciones,
  direccion,
  isLoading,
  disabled,
  onChange,
}: {
  direcciones: Address[]
  direccion: Address | null
  isLoading: boolean
  disabled: boolean
  onChange: (id: string) => void
}) {
  const [agregando, setAgregando] = useState(false)
  return (
    <div className="space-y-2 rounded-card border border-border bg-bg-card p-4">
      <label htmlFor="direccion" className="block text-sm font-medium text-text-primary">
        ¿A dónde te la enviamos?
      </label>
      {isLoading ? (
        <p className="text-sm text-text-muted">Cargando tus direcciones…</p>
      ) : direccion ? (
        <Select id="direccion" value={direccion.id} disabled={disabled} onChange={(e) => onChange(e.target.value)}>
          {direcciones.map((d) => (
            <option key={d.id} value={d.id}>
              {d.recipient_name} · {d.address_line} · {lugarDe(d)}
            </option>
          ))}
        </Select>
      ) : (
        <p className="text-sm text-text-secondary">
          Agrega una dirección para ver cuánto cuesta el envío. Si recoges en persona, no la necesitas.
        </p>
      )}
      {agregando ? (
        <div className="pt-2">
          <AddressForm
            onSaved={(nueva) => {
              onChange(nueva.id)
              setAgregando(false)
            }}
            onCancel={() => setAgregando(false)}
          />
        </div>
      ) : (
        <div className="flex flex-wrap gap-3 text-sm">
          <button type="button" className="text-azul underline" disabled={disabled} onClick={() => setAgregando(true)}>
            Agregar dirección
          </button>
          {direccion && (
            <Link to={`${ROUTES.PROFILE}#mis-direcciones`} className="text-azul underline">
              Administrar {TEXTOS_ENTREGA.misDirecciones.toLowerCase()}
            </Link>
          )}
        </div>
      )}
    </div>
  )
}
