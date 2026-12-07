import { useEffect, useRef } from 'react'
import { NavLink, useLocation } from 'react-router-dom'
import {
  Banknote,
  Bell,
  CalendarClock,
  ClipboardCheck,
  Gavel,
  Image,
  LayoutDashboard,
  MessageSquareWarning,
  Receipt,
  ScrollText,
  Users,
  type LucideIcon,
} from 'lucide-react'

import { cn } from '@/utils'

/** Cuántos elementos esperan revisión en cada cola de moderación. */
export interface PendientesAdmin {
  obras: number
  eventos: number
  subastas: number
}

interface Seccion {
  to: string
  etiqueta: string
  icono: LucideIcon
  pendientes?: keyof PendientesAdmin
}

const GRUPOS: { titulo: string; secciones: Seccion[] }[] = [
  {
    titulo: 'General',
    secciones: [
      { to: '/admin/dashboard', etiqueta: 'Resumen', icono: LayoutDashboard },
      { to: '/admin/users', etiqueta: 'Usuarios', icono: Users },
    ],
  },
  {
    titulo: 'Moderación',
    secciones: [
      { to: '/admin/artworks', etiqueta: 'Obras', icono: Image, pendientes: 'obras' },
      { to: '/admin/events', etiqueta: 'Eventos', icono: CalendarClock, pendientes: 'eventos' },
      { to: '/admin/auctions', etiqueta: 'Subastas', icono: Gavel, pendientes: 'subastas' },
    ],
  },
  {
    titulo: 'Dinero',
    secciones: [
      { to: '/admin/transactions', etiqueta: 'Transacciones', icono: Receipt },
      { to: '/admin/payouts', etiqueta: 'Pagos a artistas', icono: Banknote },
      { to: '/admin/claims', etiqueta: 'Reclamos', icono: MessageSquareWarning },
    ],
  },
  {
    titulo: 'Seguimiento',
    secciones: [
      { to: '/admin/notifications', etiqueta: 'Registro de avisos', icono: Bell },
      { to: '/admin/audit-log', etiqueta: 'Registro de auditoría', icono: ScrollText },
      { to: '/admin/pilot', etiqueta: 'Piloto', icono: ClipboardCheck },
    ],
  },
]

function Contador({ cuenta, etiqueta }: { cuenta: number; etiqueta: string }) {
  if (cuenta === 0) return null
  return (
    <span
      className="ml-auto flex h-5 min-w-5 flex-none items-center justify-center rounded-full bg-oro-fill px-1.5 text-[11px] font-bold text-on-oro"
      aria-label={`${cuenta} ${etiqueta.toLowerCase()} por revisar`}
    >
      {cuenta}
    </span>
  )
}

/**
 * Menú del panel de administración: columna fija a la izquierda en el computador y franja deslizable bajo la barra
 * superior en el celular. Las colas de moderación llevan su contador de pendientes.
 */
export function AdminNav({ pendientes }: { pendientes: PendientesAdmin }) {
  const { pathname } = useLocation()
  const franja = useRef<HTMLUListElement>(null)

  // En el celular la franja se desliza sola hasta la sección abierta: si no, «Eventos» o «Pagos» quedan fuera de la
  // pantalla y no se ve dónde se está. Solo se mueve la franja, no la página.
  useEffect(() => {
    const lista = franja.current!
    const activa = lista.querySelector<HTMLElement>('[aria-current="page"]')
    if (activa) lista.scrollLeft = activa.offsetLeft - (lista.clientWidth - activa.clientWidth) / 2
  }, [pathname])

  const enlace = ({ to, etiqueta, icono: Icono, pendientes: cola }: Seccion, compacto: boolean) => (
    <NavLink
      to={to}
      className={({ isActive }) =>
        cn(
          'flex items-center gap-2.5 rounded-xl text-sm font-medium transition-colors focus-visible:outline-2',
          compacto ? 'h-9 flex-none whitespace-nowrap px-3' : 'h-10 px-3',
          isActive
            ? 'bg-azul-tint text-azul'
            : 'text-text-secondary hover:bg-bg-subtle hover:text-text-primary',
        )
      }
    >
      <Icono size={17} aria-hidden className="flex-none" />
      <span>{etiqueta}</span>
      {cola && <Contador cuenta={pendientes[cola]} etiqueta={etiqueta} />}
    </NavLink>
  )

  return (
    <>
      {/* Celular y tableta: franja deslizable, pegada bajo la barra superior */}
      <nav
        aria-label="Secciones del panel"
        className="nc-glass sticky top-16 z-30 -mx-4 mb-6 border-b border-border px-4 py-2 md:-mx-8 md:px-8 lg:hidden"
      >
        <ul ref={franja} className="relative flex gap-1 overflow-x-auto [scrollbar-width:none]">
          {GRUPOS.flatMap((g) => g.secciones).map((s) => (
            <li key={s.to} className="flex-none">
              {enlace(s, true)}
            </li>
          ))}
        </ul>
      </nav>

      {/* Computador: columna lateral */}
      <nav aria-label="Panel de administración" className="sticky top-20 hidden self-start lg:block">
        <p className="mb-4 px-3 text-xs font-bold uppercase tracking-wider text-text-secondary">Administración</p>
        <div className="flex flex-col gap-5">
          {GRUPOS.map((grupo) => (
            <div key={grupo.titulo}>
              <p className="mb-1 px-3 text-[11px] font-semibold uppercase tracking-wide text-text-muted">
                {grupo.titulo}
              </p>
              <ul className="flex flex-col gap-0.5">
                {grupo.secciones.map((s) => (
                  <li key={s.to}>{enlace(s, false)}</li>
                ))}
              </ul>
            </div>
          ))}
        </div>
      </nav>
    </>
  )
}
