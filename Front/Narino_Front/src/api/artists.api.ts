import axios from 'axios'
import { listFrom } from './paginated'

import axiosInstance from '@/api/axiosInstance'
import type { ArtistProfile, PaginatedResponse } from '@/types'

export interface CreateArtistProfilePayload {
  artistic_name: string
  bio?: string
  trajectory?: string
  discipline?: string
  city?: string
  website_url?: string
  instagram_url?: string
  facebook_url?: string
  tiktok_url?: string
  profile_type?: string
  contact_email?: string
  contact_phone?: string
  services?: string[]
  /** El colaborador se enlaza con el slug de su perfil; vacío si no tiene. */
  members?: { name: string; trade: string; artist_slug: string }[]
}

export interface GetArtistsParams {
  search?: string
  page?: number
  page_size?: number
  // Filtros del directorio (V-0034)
  discipline?: string
  city?: string
  service?: string
  endorsed?: boolean
  ordering?: string
}

/** Los valores con que se puede filtrar el directorio de artistas (V-0034). */
export interface ArtistFilterOptions {
  disciplines: string[]
  cities: string[]
  services: string[]
}

export async function getArtistFilterOptions(): Promise<ArtistFilterOptions> {
  const { data } = await axiosInstance.get<ArtistFilterOptions>('/api/v1/artists/filter-options/')
  return data
}

export async function listArtistProfiles(
  params?: GetArtistsParams,
): Promise<ArtistProfile[]> {
  const { data } = await axiosInstance.get<
    ArtistProfile[] | PaginatedResponse<ArtistProfile>
  >('/api/v1/artists/', { params })
  return listFrom(data)
}

/** Perfil de artista del usuario autenticado, o `null` si todavía no lo ha creado. */
export async function getMyArtistProfile(): Promise<ArtistProfile | null> {
  try {
    const { data } = await axiosInstance.get<ArtistProfile>('/api/v1/artists/me/')
    return data
  } catch (error) {
    if (axios.isAxiosError(error) && error.response?.status === 404) return null
    throw error
  }
}

export async function getArtistBySlug(slug: string): Promise<ArtistProfile> {
  const { data } = await axiosInstance.get<ArtistProfile>(`/api/v1/artists/${slug}/`)
  return data
}

export async function createArtistProfile(
  payload: CreateArtistProfilePayload,
): Promise<ArtistProfile> {
  const { data } = await axiosInstance.post<ArtistProfile>('/api/v1/artists/', payload)
  return data
}

export async function updateArtistProfile(
  slug: string,
  payload: Partial<CreateArtistProfilePayload>,
): Promise<ArtistProfile> {
  const { data } = await axiosInstance.patch<ArtistProfile>(
    `/api/v1/artists/${slug}/`,
    payload,
  )
  return data
}

export async function uploadArtistProfileImage(slug: string, file: File): Promise<ArtistProfile> {
  const fd = new FormData()
  fd.append('profile_image', file)
  const { data } = await axiosInstance.patch<ArtistProfile>(`/api/v1/artists/${slug}/`, fd)
  return data
}

export async function followArtist(slug: string): Promise<{ detail: string; following: boolean }> {
  const { data } = await axiosInstance.post<{ detail: string; following: boolean }>(
    `/api/v1/artists/${slug}/follow/`,
  )
  return data
}

export interface FollowItem {
  id: string
  slug?: string
  artistic_name?: string
  first_name?: string
  last_name?: string
  avatar_url?: string
}

export async function getArtistFollowers(slug: string): Promise<FollowItem[]> {
  const { data } = await axiosInstance.get<FollowItem[] | { results?: FollowItem[] }>(
    `/api/v1/artists/${slug}/followers/`,
  )
  return listFrom(data)
}

export async function getMyFollowing(): Promise<FollowItem[]> {
  const { data } = await axiosInstance.get<FollowItem[] | { results?: FollowItem[] }>(
    '/api/v1/artists/following/',
  )
  return listFrom(data)
}
