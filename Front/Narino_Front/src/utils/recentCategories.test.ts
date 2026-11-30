import { beforeEach, describe, expect, it } from 'vitest'

import { getRecentCategories, rememberCategory } from './recentCategories'

describe('categorías consultadas hace poco (RF31)', () => {
  beforeEach(() => localStorage.clear())

  it('la más reciente va primero, sin repetir y como máximo 5', () => {
    for (const id of [1, 2, 3, 2, '4', 5, 6]) rememberCategory(id)
    expect(getRecentCategories()).toEqual([6, 5, 4, 2, 3])
  })

  it('ignora lo que no es una categoría', () => {
    for (const id of [null, undefined, '', 'pintura', 1.5]) rememberCategory(id)
    expect(getRecentCategories()).toEqual([])
  })

  it('un valor dañado en el navegador no rompe nada', () => {
    localStorage.setItem('nc_categorias_recientes', '{roto')
    expect(getRecentCategories()).toEqual([])
    localStorage.setItem('nc_categorias_recientes', '{"a":1}')
    expect(getRecentCategories()).toEqual([])
    localStorage.setItem('nc_categorias_recientes', '[3,"x",7]')
    expect(getRecentCategories()).toEqual([3, 7])
  })
})
