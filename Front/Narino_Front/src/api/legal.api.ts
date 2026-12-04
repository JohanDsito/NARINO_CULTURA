import axiosInstance from './axiosInstance'
import { normalizeUser, type User } from '@/types'

/** V-0037 (G): las versiones vigentes de los Términos y la privacidad y la comisión de hoy ("0", "10", "2.5"). */
export interface LegalInfo {
  terms_version: string
  privacy_policy_version: string
  commission_percent: string
}

/** Pública: la página de los Términos dice la comisión que lee de aquí. */
export async function getLegalInfo(): Promise<LegalInfo> {
  const { data } = await axiosInstance.get<LegalInfo>('/api/v1/legal/')
  return data
}

/** «Actualizamos los términos y la política»: acepta las dos versiones vigentes y devuelve la cuenta al día. */
export async function aceptarLegal(): Promise<User> {
  const { data } = await axiosInstance.post('/api/v1/users/me/legal/', {
    accept_privacy_policy: true,
    accept_terms: true,
  })
  return normalizeUser(data) as User
}

