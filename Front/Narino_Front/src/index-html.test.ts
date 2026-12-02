import { readFileSync } from 'node:fs'
import { resolve } from 'node:path'

import { describe, expect, it } from 'vitest'

const html = readFileSync(resolve(__dirname, '../index.html'), 'utf-8')

describe('index.html', () => {
  it('la dirección completa no viaja a otros sitios (Referrer-Policy)', () => {
    // Un enlace del correo trae su código en la dirección: a recursos de otros sitios solo llega el origen
    expect(html).toContain('<meta name="referrer" content="strict-origin-when-cross-origin" />')
  })
})
