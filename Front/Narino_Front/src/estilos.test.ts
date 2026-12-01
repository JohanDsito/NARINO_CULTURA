import { readFileSync } from 'node:fs'
import { resolve } from 'node:path'

import { describe, expect, it } from 'vitest'

const css = readFileSync(resolve(__dirname, 'index.css'), 'utf-8')
// docs/TOKENS_VISUALES.md es la fuente de los valores: la web y la app tienen una prueba que lo verifica.
const tokens = readFileSync(resolve(__dirname, '../../../docs/TOKENS_VISUALES.md'), 'utf-8')

/** Cuerpo del bloque `:root {` (claro) o `.dark {` (oscuro) de index.css. */
function bloque(selector: string) {
  const inicio = css.indexOf(`\n${selector} {`)
  expect(inicio).toBeGreaterThan(-1)
  return css.slice(inicio, css.indexOf('\n}', inicio))
}

function valorDe(cuerpo: string, variable: string) {
  const coincidencia = new RegExp(`${variable}: *([^;]+);`).exec(cuerpo)
  return coincidencia ? coincidencia[1].trim() : undefined
}

describe('index.css', () => {
  it('el fondo carnaval no lleva filter: blur (hacía lento a WebKit sin GPU y rompía las pruebas e2e)', () => {
    const inicio = css.indexOf('body::before {')
    const bloqueFondo = css.slice(inicio, css.indexOf('}', inicio))
    expect(inicio).toBeGreaterThan(-1)
    expect(bloqueFondo).toContain('radial-gradient')
    expect(bloqueFondo).not.toMatch(/filter\s*:/)
  })

  it('cada token de docs/TOKENS_VISUALES.md tiene el mismo valor en claro y en oscuro', () => {
    const claro = bloque(':root')
    const oscuro = bloque('.dark')
    const filas = tokens
      .split('\n')
      .map((linea) => linea.split('|').map((celda) => celda.trim()))
      .filter((celdas) => /^`--[a-z-]+`$/.test(celdas[2] ?? ''))

    expect(filas.length).toBeGreaterThanOrEqual(21)
    for (const celdas of filas) {
      const variable = celdas[2].replaceAll('`', '')
      expect(valorDe(claro, variable), `${variable} (claro)`).toBe(celdas[3].replaceAll('`', ''))
      expect(valorDe(oscuro, variable), `${variable} (oscuro)`).toBe(celdas[4].replaceAll('`', ''))
    }
  })

  it('los valores de la app mandan: subtle, textos secundario y tenue, tintas de tomate y magenta', () => {
    const claro = bloque(':root')
    const oscuro = bloque('.dark')
    expect(valorDe(claro, '--bg-subtle')).toBe('#EBEBED')
    expect(valorDe(claro, '--text-secondary')).toBe('#4E4E53')
    expect(valorDe(claro, '--text-muted')).toBe('#6A6A6F')
    expect(valorDe(claro, '--border')).toBe('rgba(0, 0, 0, 0.06)')
    expect(valorDe(oscuro, '--text-secondary')).toBe('#9A9AA0')
    expect(valorDe(oscuro, '--text-muted')).toBe('#84848A')
    expect(valorDe(oscuro, '--tomate')).toBe('#FF4D26')
    expect(valorDe(oscuro, '--magenta')).toBe('#FF3377')
  })

  it('el relleno magenta (#E50050) no se usa como texto sobre fondo oscuro', () => {
    expect(valorDe(bloque('.dark'), '--magenta')).not.toBe('#E50050')
  })

  it('la sombra de tarjeta y el espaciado de los títulos son los de la app', () => {
    expect(valorDe(bloque(':root'), '--shadow-card')).toBe('0 4px 24px rgba(0, 0, 0, 0.05)')
    expect(valorDe(bloque('.dark'), '--shadow-card')).toBe('0 4px 24px rgba(0, 0, 0, 0.6)')
    expect(css).toMatch(/h1 \{ letter-spacing: -0\.04em; \}/)
    expect(css).toMatch(/h2 \{ letter-spacing: -0\.03em; \}/)
    expect(css).toMatch(/h3, \.font-display \{ letter-spacing: -0\.02em; \}/)
  })

  it('el favicon dibuja la "N" como trazo (<path>), no como texto que dependa de fuentes', () => {
    const favicon = readFileSync(resolve(__dirname, '../public/favicon.svg'), 'utf-8')
    expect(favicon).toContain('<path')
    expect(favicon).not.toContain('<text')
  })
})
