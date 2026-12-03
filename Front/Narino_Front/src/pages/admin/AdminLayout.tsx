import { Outlet } from 'react-router-dom'
import { useQuery } from '@tanstack/react-query'

import { AdminNav } from '@/components/admin/admin-nav'
import { eventosPendientes, obrasPendientes, subastasPendientes } from '@/components/admin/pendientes'

/**
 * Marco de todas las secciones de administración: el menú siempre a la vista (con los pendientes de cada cola) y
 * el contenido de la sección al lado. Antes cada página traía su propio ancho y margen, y para cambiar de sección
 * había que volver al resumen.
 */
export default function AdminLayout() {
  const obras = useQuery(obrasPendientes)
  const eventos = useQuery(eventosPendientes)
  const subastas = useQuery(subastasPendientes)

  return (
    <div className="mx-auto w-full max-w-7xl px-4 pb-14 pt-16 md:px-8 lg:grid lg:grid-cols-[13.5rem_minmax(0,1fr)] lg:gap-10 lg:pt-24">
      <AdminNav
        pendientes={{
          obras: obras.data?.length ?? 0,
          eventos: eventos.data?.length ?? 0,
          subastas: subastas.data?.length ?? 0,
        }}
      />
      <div className="min-w-0">
        <Outlet />
      </div>
    </div>
  )
}
