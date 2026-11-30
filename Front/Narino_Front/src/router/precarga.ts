import { matchRoutes, type RouteObject } from 'react-router-dom'

let rutas: RouteObject[] = []
const pedidas = new WeakSet<object>()

/** El router registra aquí su árbol de rutas: así la precarga no importa el router (evita un ciclo con AppLayout). */
export function registrarRutas(arbol: RouteObject[]) {
  rutas = arbol
}

/**
 * Descarga de antemano el chunk de la página a la que apunta `href` (enlace interno). Cuando la persona navega,
 * el router vuelve a pedir el mismo módulo y el navegador ya lo tiene: la página cambia sin esperar la red.
 */
export function precargarRuta(href: string) {
  const url = new URL(href, window.location.origin)
  if (url.origin !== window.location.origin) return
  for (const { route } of matchRoutes(rutas, url.pathname) ?? []) {
    const lazy = route.lazy
    if (typeof lazy !== 'function' || pedidas.has(lazy)) continue
    pedidas.add(lazy)
    // Si la red falla, se olvida el intento: la navegación real volverá a pedir el chunk y mostrará su error
    Promise.resolve(lazy()).catch(() => pedidas.delete(lazy))
  }
}
