import { useEffect } from 'react'

import { precargarRuta } from '@/router/precarga'

function alIntentar(event: Event) {
  const enlace = (event.target as Element | null)?.closest?.('a[href]')
  if (enlace) precargarRuta((enlace as HTMLAnchorElement).href)
}

const EVENTOS = ['pointerover', 'focusin', 'pointerdown'] as const

/** Precarga el chunk de una ruta en cuanto el puntero pasa por su enlace, lo enfoca el teclado o lo toca un dedo. */
export function usePrecargaAlIntentar() {
  useEffect(() => {
    for (const tipo of EVENTOS) document.addEventListener(tipo, alIntentar, { passive: true })
    return () => {
      for (const tipo of EVENTOS) document.removeEventListener(tipo, alIntentar)
    }
  }, [])
}
