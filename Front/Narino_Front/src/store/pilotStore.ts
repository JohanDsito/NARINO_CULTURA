import { create } from 'zustand'
import { persist } from 'zustand/middleware'

interface PilotStore {
  /** Código de ingreso de la prueba piloto guiada en este navegador, o null si no está en una prueba. */
  codigo: string | null
  /** Búsquedas de músicos con resultados: la franja manda la de la T4 si está en curso. */
  busquedas: number
  entrar: (codigo: string) => void
  salir: () => void
  marcarBusqueda: () => void
}

/** El modo piloto de este navegador. El código se guarda para que la prueba siga aunque se recargue la página. */
export const usePilotStore = create<PilotStore>()(
  persist(
    (set) => ({
      codigo: null,
      busquedas: 0,
      entrar: (codigo) => set({ codigo }),
      salir: () => set({ codigo: null }),
      marcarBusqueda: () => set((s) => ({ busquedas: s.busquedas + 1 })),
    }),
    { name: 'nc-piloto', partialize: (s) => ({ codigo: s.codigo }) },
  ),
)
