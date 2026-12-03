import axiosInstance from './axiosInstance'
import type { Event } from './events.api'
import type { Artwork } from '@/types'
import type { MusicalWork } from '@/types/musician'

/** Motivo de una recomendación (services/recommendations.py del backend). */
export type RecommendationReason =
  | 'FOLLOWED_ARTIST'
  | 'CATEGORY'
  | 'POPULAR'
  | 'EVENT_TYPE'
  | 'UPCOMING'
  | 'FOLLOWED_MUSICIAN'
  | 'GENRE'
  | 'NEW'
  | 'MOST_FOLLOWED'

/** El músico de un tema recomendado (V-0033): lo que la tarjeta necesita para el enlace, el género y «Seguir». */
export interface RecommendedMusician {
  id: string
  slug: string
  artistic_name: string
  avatar_url: string
  genres: string[]
  followers_count: number
  is_following: boolean
}

export type RecommendedArtwork = Artwork & { recommendation_reason: RecommendationReason }
export type RecommendedEvent = Event & { recommendation_reason: RecommendationReason }
export type RecommendedMusic = Omit<MusicalWork, 'musician'> & {
  musician: RecommendedMusician
  recommendation_reason: RecommendationReason
}

export interface Recommendations {
  artworks: RecommendedArtwork[]
  events: RecommendedEvent[]
  /** Temas de músicos (V-0033); una versión anterior del backend no lo manda. */
  music: RecommendedMusic[]
}

/** RF31: obras, eventos y música recomendados. `categories` son las que la persona consultó hace poco, de la más reciente. */
export async function getRecommendations(categories: number[]): Promise<Recommendations> {
  const params = categories.length ? { categories: categories.join(',') } : undefined
  const { data } = await axiosInstance.get<Partial<Recommendations>>('/api/v1/artworks/recommendations/', { params })
  return { artworks: data.artworks ?? [], events: data.events ?? [], music: data.music ?? [] }
}
