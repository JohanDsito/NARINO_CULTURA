import { beforeEach, describe, expect, it } from 'vitest'

import { usePilotStore } from '@/store/pilotStore'

describe('modo piloto del navegador', () => {
  beforeEach(() => {
    localStorage.clear()
    usePilotStore.setState({ codigo: null, busquedas: 0 })
  })

  it('entra, cuenta las búsquedas y sale; solo el código se guarda para después de recargar', () => {
    usePilotStore.getState().entrar('ABC234')
    usePilotStore.getState().marcarBusqueda()
    usePilotStore.getState().marcarBusqueda()
    expect(usePilotStore.getState()).toMatchObject({ codigo: 'ABC234', busquedas: 2 })
    expect(JSON.parse(localStorage.getItem('nc-piloto')!).state).toEqual({ codigo: 'ABC234' })
    usePilotStore.getState().salir()
    expect(usePilotStore.getState().codigo).toBeNull()
  })
})
