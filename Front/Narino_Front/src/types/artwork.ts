// Matches backend apps.artworks.models.Artwork exactly.
export type ArtworkStatus = 'DISPONIBLE' | 'EN_SUBASTA' | 'VENDIDA' | 'INACTIVA'

export interface Category {
  id: number
  name: string
  slug: string
  description?: string
}

export interface ArtworkImage {
  id: string
  image_url: string
  order: number
  // No is_primary — derive primary image as the one with order === 0
}

export interface Artwork {
  id: string                              // UUID
  title: string
  description: string
  price: string                           // DecimalField serializes as string in DRF
  category: number | null                 // FK id (write + read)
  category_detail?: Category | null       // nested object (read-only)
  technique: string
  dimensions: string
  material: string
  /** Medidas para cotizar el envío (V-0037), opcionales: DecimalField → string. Con alto y ancho, el backend arma
   * `dimensions` («60 × 40 × 3 cm») */
  height_cm?: string | null
  width_cm?: string | null
  depth_cm?: string | null
  weight_kg?: string | null
  is_fragile?: boolean
  status: ArtworkStatus
  main_image_url: string
  ai_tags: Record<string, unknown>
  ai_description: string
  views_count: number
  /** Obra de prueba del piloto (V-0036): solo se compra dentro de una sesión del piloto y no sale en el catálogo. */
  is_pilot_test?: boolean
  images: ArtworkImage[]
  artist: string                          // ArtistProfile UUID FK
  artist_slug?: string
  /** Nombre artístico del artista de la obra (solo lectura). */
  artist_name?: string
  created_at: string
  updated_at: string
}
