import { describe, it, expect, beforeEach } from 'vitest'

import {
  useAuthStore,
  type User,
} from '@/store/authStore'

const user: User = {
  id: '1',
  email: 'ana@test.com',
  first_name: 'Ana',
  last_name: 'Mora',
  role: 'artist',
  is_verified: true,
}

describe('authStore', () => {
  beforeEach(() => {
    localStorage.clear()

    useAuthStore.setState({
      user: null,
      accessToken: null,
      refreshToken: null,
      isAuthenticated: false,
    })
  })

  it('sets authenticated state and persists tokens', () => {
    useAuthStore.getState().setAuth(
      user,
      'access-token',
      'refresh-token',
    )

    expect(useAuthStore.getState()).toMatchObject({
      user: {
        role: 'artist',
      },
      accessToken: 'access-token',
      refreshToken: 'refresh-token',
      isAuthenticated: true,
    })

    expect(
      localStorage.getItem('access_token'),
    ).toBe('access-token')

    expect(
      localStorage.getItem('refresh_token'),
    ).toBe('refresh-token')
  })

  it('setTokens reemplaza solo los tokens y deja al usuario', () => {
    useAuthStore.getState().setAuth(user, 'access-token', 'refresh-token')

    useAuthStore.getState().setTokens('access-nuevo', 'refresh-nuevo')

    expect(useAuthStore.getState()).toMatchObject({
      user,
      accessToken: 'access-nuevo',
      refreshToken: 'refresh-nuevo',
      isAuthenticated: true,
    })
    expect(localStorage.getItem('access_token')).toBe('access-nuevo')
    expect(localStorage.getItem('refresh_token')).toBe('refresh-nuevo')
  })

  it('clears state and tokens on logout', () => {
    useAuthStore.getState().setAuth(
      user,
      'access-token',
      'refresh-token',
    )

    useAuthStore.getState().logout()

    expect(useAuthStore.getState()).toMatchObject({
      user: null,
      accessToken: null,
      refreshToken: null,
      isAuthenticated: false,
    })

    expect(
      localStorage.getItem('access_token'),
    ).toBeNull()

    expect(
      localStorage.getItem('refresh_token'),
    ).toBeNull()
  })

  it('replaces the tokens without touching the user (state and localStorage)', () => {
    useAuthStore.getState().setAuth(user, 'access-token', 'refresh-token')

    useAuthStore.getState().setTokens('new-access', 'new-refresh')

    expect(useAuthStore.getState()).toMatchObject({
      accessToken: 'new-access',
      refreshToken: 'new-refresh',
      isAuthenticated: true,
      user: { email: 'ana@test.com' },
    })
    expect(localStorage.getItem('access_token')).toBe('new-access')
    expect(localStorage.getItem('refresh_token')).toBe('new-refresh')
  })

  it('updates and normalizes the current user', () => {
    useAuthStore.getState().setAuth(
      user,
      'access-token',
      'refresh-token',
    )

    useAuthStore.getState().updateUser({
      role: 'admin',
      first_name: 'Admin',
    })

    expect(
      useAuthStore.getState().user,
    ).toMatchObject({
      first_name: 'Admin',
      role: 'admin',
    })
  })
})