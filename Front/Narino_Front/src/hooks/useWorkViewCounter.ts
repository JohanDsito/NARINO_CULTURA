import { useCallback } from 'react'

import { registerWorkView } from '@/api/musicians.api'
import { useAuthStore } from '@/store/authStore'

const STORAGE_KEY = 'nc_vistas_obras'

function counted(): Set<string> {
  try {
    return new Set(JSON.parse(sessionStorage.getItem(STORAGE_KEY) ?? '[]') as string[])
  } catch {
    return new Set()
  }
}

function save(ids: Set<string>) {
  sessionStorage.setItem(STORAGE_KEY, JSON.stringify([...ids]))
}

/**
 * Cuenta una vista de una obra musical cuando la persona la abre (Spotify, SoundCloud o YouTube).
 * Solo con sesión (el endpoint lo exige) y una vez por obra en esta sesión del navegador, para no inflar la
 * popularidad del músico. Si el servidor falla, la marca se quita y la próxima apertura lo vuelve a intentar;
 * no se avisa a la persona porque no es algo que ella pidió.
 */
export function useWorkViewCounter() {
  const isAuthenticated = useAuthStore((s) => s.isAuthenticated)
  return useCallback(
    (workId: string) => {
      if (!isAuthenticated) return
      const ids = counted()
      if (ids.has(workId)) return
      ids.add(workId)
      save(ids)
      registerWorkView(workId).catch(() => {
        const again = counted()
        again.delete(workId)
        save(again)
      })
    },
    [isAuthenticated],
  )
}
