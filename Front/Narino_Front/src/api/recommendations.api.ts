import axiosInstance from './axiosInstance'
import type { Event } from './events.api'
import type { Artwork } from '@/types'

/** Motivo de una recomendación (services/recommendations.py del backend). */
export type RecommendationReason = 'FOLLOWED_ARTIST' | 'CATEGORY' | 'POPULAR' | 'EVENT_TYPE' | 'UPCOMING'

export type RecommendedArtwork = Artwork & { recommendation_reason: RecommendationReason }
export type RecommendedEvent = Event & { recommendation_reason: RecommendationReason }

export interface Recommendations {
  artworks: RecommendedArtwork[]
  events: RecommendedEvent[]
}

/** RF31: obras y eventos recomendados. `categories` son las que la persona consultó hace poco, de la más reciente. */
export async function getRecommendations(categories: number[]): Promise<Recommendations> {
  const params = categories.length ? { categories: categories.join(',') } : undefined
  const { data } = await axiosInstance.get<Partial<Recommendations>>('/api/v1/artworks/recommendations/', { params })
  return { artworks: data.artworks ?? [], events: data.events ?? [] }
}
