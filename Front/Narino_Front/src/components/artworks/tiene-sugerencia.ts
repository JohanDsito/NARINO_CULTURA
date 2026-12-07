import type { Artwork } from '@/types'

/** Hay una descripción sugerida con IA por revisar: existe y no es ya la descripción de la obra (#S2). */
export function tieneSugerencia(artwork: Pick<Artwork, 'ai_description' | 'description'>) {
  const sugerida = artwork.ai_description.trim()
  return sugerida !== '' && sugerida !== artwork.description.trim()
}
