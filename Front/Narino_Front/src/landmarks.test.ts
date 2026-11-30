import { readFileSync, readdirSync, statSync } from 'node:fs'
import { join, relative, resolve } from 'node:path'

import { describe, expect, it } from 'vitest'

// Un documento solo puede tener un <main> visible (W3C, CP-W3C-021). Lo pone AppLayout, que envuelve todas las
// rutas: si una página o un componente pone otro, queda anidado dentro del del layout.
const SRC = resolve(__dirname)
const LAYOUT = 'components/layout/app-layout.tsx'

function archivosTsx(dir: string): string[] {
  return readdirSync(dir).flatMap((nombre) => {
    const ruta = join(dir, nombre)
    if (statSync(ruta).isDirectory()) return archivosTsx(ruta)
    return nombre.endsWith('.tsx') && !nombre.includes('.test.') ? [ruta] : []
  })
}

describe('landmarks', () => {
  const archivos = archivosTsx(SRC).map((ruta) => ({
    nombre: relative(SRC, ruta).replaceAll('\\', '/'),
    codigo: readFileSync(ruta, 'utf-8'),
  }))

  it('recorre las páginas y los componentes', () => {
    expect(archivos.length).toBeGreaterThan(100)
    expect(archivos.map((a) => a.nombre)).toContain(LAYOUT)
  })

  it('solo AppLayout pone el elemento <main>', () => {
    const conMain = archivos.filter((a) => /<main[\s>]/.test(a.codigo)).map((a) => a.nombre)
    expect(conMain).toEqual([LAYOUT])
  })
})
