// Matches backend apps.musicians.models.MusicianProfile exactly.
import type { ContactoPublico } from './contacto'
export type AggregationType = 'SOLISTA' | 'BANDA' | 'DJ' | 'COLECTIVO' | 'DUO' | 'TRIO'

export interface MusicGenre {
  id: number
  name: string
  slug: string
  description: string
  icon: string
}

export interface MusicianProfile {
  id: string
  user_id: string
  artistic_name: string
  slug: string
  aggregation_type: AggregationType
  city: string
  region: string
  bio: string
  founding_year?: number
  genres: MusicGenre[]
  spotify_url: string
  soundcloud_url: string
  apple_music_url: string
  /** V-0035: el teléfono y los enlaces de su cuenta, si los publicó; nunca un correo. */
  contact: ContactoPublico | null
  profile_image_url: string
  is_verified: boolean
  is_active: boolean
  followers_count: number
  popularity_score: number
  is_following?: boolean
  average_rating?: number
  reviews_count?: number
  works_count?: number
  /** Slug de su perfil de artista, si también publica obras de arte; null si no. */
  artist_profile_slug?: string | null
  artist_profile_id?: string | null
  created_at: string
  updated_at: string
}

export interface MusicalWork {
  id: string
  musician: string                        // MusicianProfile UUID FK
  title: string
  work_type: 'VIDEO' | 'LIVE' | 'STUDIO' | 'COVER' | 'PODCAST'
  youtube_url: string
  soundcloud_embed: string
  spotify_track_url: string
  audio_file: string
  thumbnail: string
  description: string
  release_date?: string
  views_count: number
  duration_seconds?: number
  is_featured: boolean
  created_at: string
  updated_at: string
}

/** Obra del catálogo público de música (`GET musicians/works/catalog/`): la obra y quién la hizo. */
export interface MusicalWorkCatalogItem extends MusicalWork {
  musician_name: string
  musician_slug: string
  /** Foto del músico; vacía si no tiene. */
  musician_image_url: string
}

export interface MusicianReview {
  id: string
  musician: string
  reviewer: string
  reviewer_name: string
  /** `true` si la reseña es de quien la está viendo. */
  is_mine: boolean
  rating: number
  comment: string
  created_at: string
}

export interface MusicDiscoveryResult {
  query: string
  filters_applied: Record<string, unknown>
  count: number
  results: MusicianProfile[]
}
