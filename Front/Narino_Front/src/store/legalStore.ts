import { create } from 'zustand'

/**
 * V-0037 (G): «Actualizamos los términos y la política». Se abre sola al entrar con una cuenta que debe aceptar las
 * versiones vigentes, y otra vez cuando una acción responde `legal_pending`. «Ahora no» la cierra hasta la próxima
 * acción que la necesite: la persona sigue navegando.
 */
interface LegalState {
  /** La abrió una acción que la necesita */
  pedida: boolean
  /** La cuenta que la cerró en esta visita: para ella ya no se abre sola, solo cuando una acción la pide */
  cerradaPor: string | null
  pedir: () => void
  cerrar: (cuenta: string | null) => void
}

export const useLegalStore = create<LegalState>()((set) => ({
  pedida: false,
  cerradaPor: null,
  pedir: () => set({ pedida: true }),
  cerrar: (cuenta) => set({ pedida: false, cerradaPor: cuenta }),
}))
