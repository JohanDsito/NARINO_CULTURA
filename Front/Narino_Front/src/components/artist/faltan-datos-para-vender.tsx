import { Link } from 'react-router-dom'
import { TriangleAlert } from 'lucide-react'

import { missingSaleData } from '@/api/shipping.api'
import { ROUTES } from '@/constants/routes'
import { TEXTOS_ENTREGA } from '@/constants/textos-entrega'
import { getApiErrorMessage } from '@/utils/apiError'

/**
 * Lo que le falta al artista para vender (V-0037), cuando el backend no deja crear la obra a la venta o abrir la
 * subasta: el mensaje del backend y un enlace a la sección del perfil que tiene que completar. Otro error: nada.
 */
export function FaltanDatosParaVender({ error }: { error: unknown }) {
  const faltan = missingSaleData(error)
  if (!faltan) return null
  const seccion = faltan.includes('payout_account') ? '#datos-de-pago' : '#envios'
  return (
    <div role="alert" className="flex flex-col gap-2 rounded-card border border-oro/40 bg-oro-pale/40 p-4 text-sm sm:flex-row sm:items-center sm:justify-between">
      <p className="flex items-start gap-2 text-text-primary">
        <TriangleAlert size={18} className="mt-0.5 flex-none text-oro" aria-hidden />
        {getApiErrorMessage(error)}
      </p>
      <Link to={`${ROUTES.DASHBOARD.PROFILE}${seccion}`} className="font-semibold text-azul underline">
        {TEXTOS_ENTREGA.completarDatosParaVender}
      </Link>
    </div>
  )
}
