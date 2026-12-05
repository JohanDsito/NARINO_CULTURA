import { useCallback, useRef } from 'react'

/**
 * Dos toques seguidos al botón mandan una sola petición: mientras la primera está en curso, las demás se ignoran.
 * `isPending` de React Query llega un render tarde; esta marca se pone en el mismo toque. El error lo avisa el
 * `onError` de la mutación.
 */
export function useUnSoloEnvio<V>(enviar: (valores: V) => Promise<unknown>) {
  const enCurso = useRef(false)
  return useCallback(
    async (valores: V) => {
      if (enCurso.current) return
      enCurso.current = true
      try {
        await enviar(valores)
      } catch {
        // onError ya avisó; se puede intentar de nuevo
      } finally {
        enCurso.current = false
      }
    },
    [enviar],
  )
}
