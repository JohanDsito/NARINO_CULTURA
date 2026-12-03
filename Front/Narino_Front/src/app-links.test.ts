import { readFileSync } from 'node:fs'
import { resolve } from 'node:path'

import { describe, expect, it } from 'vitest'

// El pago que se inicia en la app vuelve a `/payment/pending/<orden>` de la web, y el QR del piloto abre
// `/piloto/<token>` (#515). Con estos dos archivos Android abre la app en esas direcciones (App Link verificado): la web
// publica qué app puede abrirla y la app declara las direcciones.
const raiz = resolve(__dirname, '../../..')
const assetlinks = JSON.parse(readFileSync(resolve(__dirname, '../public/.well-known/assetlinks.json'), 'utf-8'))
const gradle = readFileSync(resolve(raiz, 'narino_mobile/android/app/build.gradle.kts'), 'utf-8')
const manifiesto = readFileSync(resolve(raiz, 'narino_mobile/android/app/src/main/AndroidManifest.xml'), 'utf-8')

describe('App Links del retorno del pago y del piloto', () => {
  it('assetlinks.json autoriza a la app de este repositorio, con la huella de su firma', () => {
    const [{ relation, target }] = assetlinks
    expect(relation).toEqual(['delegate_permission/common.handle_all_urls'])
    expect(target.namespace).toBe('android_app')
    expect(gradle).toContain(`applicationId = "${target.package_name}"`)
    expect(target.sha256_cert_fingerprints).toHaveLength(1)
    expect(target.sha256_cert_fingerprints[0]).toMatch(/^([0-9A-F]{2}:){31}[0-9A-F]{2}$/)
  })

  it('la app declara las dos direcciones, verificadas, solo en el dominio de la web', () => {
    const filtro = manifiesto.match(/<intent-filter android:autoVerify="true">[\s\S]*?<\/intent-filter>/)![0]
    expect(filtro).toContain('android:pathPrefix="/payment/pending/"')
    expect(filtro).toContain('android:pathPrefix="/piloto/"')
    // Solo el dominio que sirve assetlinks.json: en Android 11 o inferior, si un dominio del filtro no se verifica (por
    // ejemplo, uno que no resuelve), Android no verifica ninguno y el enlace abre el navegador en vez de la app
    expect([...filtro.matchAll(/android:host="([^"]+)"/g)].map((m) => m[1])).toEqual(['narinocultura.uk'])
  })
})
