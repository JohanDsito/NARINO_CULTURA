import { useEffect, type RefObject } from 'react'

import { precargarRuta } from '@/router/precarga'

/**
 * Precarga las rutas de los enlaces de `contenedor` cuando llega a la pantalla. Se usa en el pie: en un celular no
 * hay puntero que pase por el enlace antes del toque, así que «Artistas» ya está descargada cuando se toca.
 */
export function usePrecargaVisible(contenedor: RefObject<HTMLElement | null>) {
  useEffect(() => {
    if (typeof IntersectionObserver === 'undefined') return
    const observer = new IntersectionObserver((entries) => {
      if (!entries.some((e) => e.isIntersecting)) return
      observer.disconnect()
      for (const enlace of (contenedor.current as HTMLElement).querySelectorAll('a[href]')) {
        precargarRuta((enlace as HTMLAnchorElement).href)
      }
    })
    // El efecto corre después de montar: la referencia ya existe
    observer.observe(contenedor.current as HTMLElement)
    return () => observer.disconnect()
  }, [contenedor])
}
