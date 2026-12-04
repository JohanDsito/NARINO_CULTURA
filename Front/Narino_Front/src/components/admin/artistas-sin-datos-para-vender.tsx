import { Link } from 'react-router-dom'
import { useQuery } from '@tanstack/react-query'
import { TriangleAlert } from 'lucide-react'

import { getSellersMissingData } from '@/api/shipping.api'
import { ROUTES } from '@/constants/routes'
import type { MissingSaleData } from '@/types'

const FALTA: Record<MissingSaleData, string> = { payout_account: 'datos de pago', shipping: 'envíos' }

/**
 * Artistas con obras a la venta a los que les faltan los datos de pago o los envíos (V-0037): sus obras no se
 * pueden comprar ni publicar a la venta. Ya recibieron el aviso; aquí se ve a quién escribirle. Vacía, no se muestra.
 */
export function ArtistasSinDatosParaVender() {
  const { data = [] } = useQuery({ queryKey: ['sellers-missing-data'], queryFn: getSellersMissingData })
  if (data.length === 0) return null
  return (
    <section aria-labelledby="sin-datos" className="mb-5 space-y-3 rounded-card border border-oro/40 bg-oro-pale/40 p-4">
      <h2 id="sin-datos" className="flex items-center gap-2 font-display text-[16px] font-bold text-text-primary">
        <TriangleAlert size={18} aria-hidden />
        {data.length === 1 ? 'Un artista no puede vender todavía' : `${data.length} artistas no pueden vender todavía`}
      </h2>
      <p className="text-sm text-text-secondary">
        Tienen obras a la venta, pero les faltan datos para recibir el pago o entregar. Ya les avisamos.
      </p>
      <ul className="divide-y divide-border text-sm">
        {data.map((a) => (
          <li key={a.artist_id} className="flex flex-wrap items-center justify-between gap-2 py-2">
            <span>
              <Link to={ROUTES.ARTIST_DETAIL(a.slug)} className="font-medium text-text-primary hover:underline">
                {a.artistic_name}
              </Link>{' '}
              <span className="text-text-secondary">{a.email}</span>
            </span>
            <span className="text-text-secondary">
              {a.for_sale_count} {a.for_sale_count === 1 ? 'obra' : 'obras'} a la venta · le faltan{' '}
              {a.missing.map((m) => FALTA[m] ?? m).join(' y ')}
            </span>
          </li>
        ))}
      </ul>
    </section>
  )
}
