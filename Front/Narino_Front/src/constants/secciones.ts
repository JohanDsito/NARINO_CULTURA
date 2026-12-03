/**
 * Las páginas que comparten un lugar en la barra (V-0033): cada una conserva su ruta, así los enlaces viejos
 * (`/artists`, `/musicians`, `/marketplace`, `/auctions`) abren la pestaña que les corresponde.
 */
export interface PestanaSeccion {
  to: string
  label: string
}

export const PESTANAS_ARTISTAS: readonly PestanaSeccion[] = [
  { to: '/artists', label: 'Artistas' },
  { to: '/musicians', label: 'Músicos' },
]

export const PESTANAS_TIENDA: readonly PestanaSeccion[] = [
  { to: '/marketplace', label: 'Tienda' },
  { to: '/auctions', label: 'Subastas' },
]
