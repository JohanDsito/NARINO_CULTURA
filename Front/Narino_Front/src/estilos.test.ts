import { readFileSync } from 'node:fs'
import { resolve } from 'node:path'

import { describe, expect, it } from 'vitest'

const css = readFileSync(resolve(__dirname, 'index.css'), 'utf-8')

describe('index.css', () => {
  it('el fondo carnaval no lleva filter: blur (hacía lento a WebKit sin GPU y rompía las pruebas e2e)', () => {
    const inicio = css.indexOf('body::before {')
    const bloque = css.slice(inicio, css.indexOf('}', inicio))
    expect(inicio).toBeGreaterThan(-1)
    expect(bloque).toContain('radial-gradient')
    expect(bloque).not.toMatch(/filter\s*:/)
  })
})
