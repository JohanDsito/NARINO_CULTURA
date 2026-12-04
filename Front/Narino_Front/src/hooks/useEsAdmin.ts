import { useAuthStore } from '@/store/authStore'

/**
 * `true` si la sesión es de un administrador. El administrador modera y crea eventos institucionales: no compra, no
 * puja, no sigue ni guarda favoritos (V-0035), así que esas acciones no se le muestran.
 */
export function useEsAdmin(): boolean {
  return useAuthStore((s) => s.user?.role === 'admin')
}
