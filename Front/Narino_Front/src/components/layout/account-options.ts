import { ROUTES } from '@/constants/routes'
import { TEXTOS_ENTREGA } from '@/constants/textos-entrega'
import { TEXTOS_PERFIL } from '@/constants/textos-perfil'
import type { User } from '@/types/auth'
import { getArtistDashboardPath } from '@/utils/artistDiscipline'

interface Opcion {
  to: string
  label: string
}

/** Opciones del menú de la cuenta según el rol (#512). «Mi perfil» va primero y «Cerrar sesión» al final. */
export function opcionesDeLaCuenta(user: User, tienePerfilMusical: boolean): Opcion[] {
  const propias: Opcion[] =
    user.role === 'buyer'
      ? [
          { to: ROUTES.ORDERS, label: 'Mis pedidos' },
          { to: ROUTES.FAVORITES, label: 'Favoritos' },
        ]
      : user.role === 'artist'
        ? [
            { to: getArtistDashboardPath(user.id), label: 'Mi panel' },
            { to: ROUTES.DASHBOARD.PROFILE, label: 'Perfil artístico' },
            ...(tienePerfilMusical ? [{ to: ROUTES.DASHBOARD.MUSICIAN.PROFILE, label: TEXTOS_PERFIL.perfilMusical }] : []),
            { to: ROUTES.DASHBOARD.PAYOUTS, label: 'Mis pagos' },
            { to: `${ROUTES.DASHBOARD.PROFILE}#datos-de-pago`, label: 'Datos de pago' },
            { to: `${ROUTES.DASHBOARD.PROFILE}#envios`, label: TEXTOS_ENTREGA.envios },
          ]
        : user.role === 'cultural_manager'
          ? [{ to: ROUTES.EVENTS, label: 'Eventos' }]
          : [{ to: ROUTES.ADMIN.DASHBOARD, label: 'Panel de administración' }]
  return [{ to: ROUTES.PROFILE, label: TEXTOS_PERFIL.miPerfil }, ...propias]
}
