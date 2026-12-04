import { useState } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { MapPin } from 'lucide-react'
import { toast } from 'sonner'

import { deleteAddress, getAddresses, updateAddress } from '@/api/shipping.api'
import { AddressForm } from '@/components/shipping/address-form'
import { Button } from '@/components/ui/button'
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card'
import { ConfirmDialog } from '@/components/ui/confirm-dialog'
import { Skeleton } from '@/components/ui/skeleton'
import { TEXTOS_ENTREGA } from '@/constants/textos-entrega'
import type { Address } from '@/types'
import { getApiErrorMessage } from '@/utils/apiError'
import { ADDRESSES_QUERY_KEY, lugarDe } from '@/utils/entrega'

function Direccion({ address, onEdit }: { address: Address; onEdit: () => void }) {
  const queryClient = useQueryClient()
  const [borrando, setBorrando] = useState(false)
  const alTerminar = { onError: (error: unknown) => toast.error(getApiErrorMessage(error)) }
  const principal = useMutation({
    mutationFn: () => updateAddress(address.id, { is_default: true }),
    onSuccess: () => queryClient.invalidateQueries({ queryKey: ADDRESSES_QUERY_KEY }),
    ...alTerminar,
  })
  const borrar = useMutation({
    mutationFn: () => deleteAddress(address.id),
    onSuccess: async () => {
      await queryClient.invalidateQueries({ queryKey: ADDRESSES_QUERY_KEY })
      toast.success('Borramos la dirección.')
    },
    ...alTerminar,
  })

  return (
    <li className="flex flex-col gap-3 rounded-card border border-border p-4 sm:flex-row sm:items-start sm:justify-between">
      <div className="min-w-0 text-sm">
        <p className="font-medium text-text-primary">
          {address.recipient_name} · {address.recipient_phone}
          {address.is_default && (
            <span className="ml-2 rounded-tag bg-selva-pale px-2 py-0.5 text-[11px] font-medium text-selva">Principal</span>
          )}
        </p>
        <p className="text-text-secondary">
          {address.address_line}
          {address.neighborhood && `, ${address.neighborhood}`} · {lugarDe(address)}
        </p>
        {address.instructions && <p className="text-text-secondary">{address.instructions}</p>}
      </div>
      <div className="flex flex-wrap gap-2">
        {!address.is_default && (
          <Button size="sm" variant="outline" disabled={principal.isPending} onClick={() => principal.mutate()}>
            Hacerla principal
          </Button>
        )}
        <Button size="sm" variant="outline" onClick={onEdit}>
          Editar
        </Button>
        <Button size="sm" variant="ghost" disabled={borrar.isPending} onClick={() => setBorrando(true)}>
          Borrar
        </Button>
      </div>
      <ConfirmDialog
        open={borrando}
        title="¿Borrar esta dirección?"
        description="Las compras que ya hiciste a esta dirección no cambian."
        confirmLabel="Borrar"
        tone="danger"
        onCancel={() => setBorrando(false)}
        onConfirm={() => {
          setBorrando(false)
          borrar.mutate()
        }}
      />
    </li>
  )
}

/** «Mis direcciones» (V-0037): a dónde llegan las obras que compras. Se eligen en el carrito. */
export function AddressesSection() {
  const { data, isLoading } = useQuery({ queryKey: ADDRESSES_QUERY_KEY, queryFn: getAddresses })
  // 'nueva', el id de la que se edita, o null
  const [editando, setEditando] = useState<string | null>(null)
  const direcciones = data ?? []

  return (
    <Card id="mis-direcciones">
      <CardHeader className="pb-3">
        <CardTitle nivel={2} className="flex items-center gap-2 text-lg">
          <MapPin size={18} aria-hidden />
          {TEXTOS_ENTREGA.misDirecciones}
        </CardTitle>
        <p className="text-sm text-text-secondary">A dónde te llevamos las obras que compras. La eliges en el carrito.</p>
      </CardHeader>
      <CardContent className="flex flex-col gap-4">
        {isLoading ? (
          <Skeleton className="h-24 w-full" />
        ) : (
          <>
            {direcciones.length === 0 && editando === null && (
              <p className="text-sm text-text-secondary">Todavía no guardas ninguna dirección.</p>
            )}
            <ul className="flex flex-col gap-3" aria-label={TEXTOS_ENTREGA.misDirecciones}>
              {direcciones.map((address) =>
                editando === address.id ? (
                  <li key={address.id} className="rounded-card border border-border p-4">
                    <AddressForm address={address} onSaved={() => setEditando(null)} onCancel={() => setEditando(null)} />
                  </li>
                ) : (
                  <Direccion key={address.id} address={address} onEdit={() => setEditando(address.id)} />
                ),
              )}
            </ul>
            {editando === 'nueva' ? (
              <div className="rounded-card border border-border p-4">
                <AddressForm onSaved={() => setEditando(null)} onCancel={() => setEditando(null)} />
              </div>
            ) : (
              <Button variant="outline" className="self-start" onClick={() => setEditando('nueva')}>
                Agregar dirección
              </Button>
            )}
          </>
        )}
      </CardContent>
    </Card>
  )
}
