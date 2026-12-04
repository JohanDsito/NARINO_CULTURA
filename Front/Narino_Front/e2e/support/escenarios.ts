import { execFileSync } from 'node:child_process'
import path from 'node:path'
import { fileURLToPath } from 'node:url'

// La prueba corre en la misma máquina que el back e2e: hereda DJANGO_SETTINGS_MODULE y DATABASE_URL
const BACKEND = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../../../../Backend/narinocultura_backend')
const PYTHON = process.env.E2E_PYTHON ?? 'python'

export interface SubastaSinPagar {
  artista: string
  ganador: string
  segundo: string
  obra: string
  /** Orden por pagar: la ofrecida al segundo postor o, con `sinVencer`, la del ganador. */
  orden: string
}

/**
 * #508: una subasta cuyo ganador no pagó a tiempo, con la obra ofrecida a quien hizo la segunda mejor puja.
 * Las 48 horas no se esperan: `manage.py e2e_subasta_sin_pagar` cierra la subasta y vence el plazo con las
 * mismas tareas programadas de producción. Las tres cuentas son nuevas y usan [clave].
 * Con `sinVencer` se detiene tras el cierre: el ganador tiene su orden pendiente y dentro del plazo (#511).
 */
export function subastaSinPagar(clave: string, { sinVencer = false } = {}): SubastaSinPagar {
  const args = ['manage.py', 'e2e_subasta_sin_pagar', '--clave', clave, ...(sinVencer ? ['--sin-vencer'] : [])]
  const salida = execFileSync(PYTHON, args, {
    cwd: BACKEND,
    encoding: 'utf8',
  })
  const json = salida.split('\n').find((linea) => linea.startsWith('{"artista"'))
  if (!json) throw new Error(`e2e_subasta_sin_pagar no devolvió el escenario:\n${salida}`)
  return JSON.parse(json) as SubastaSinPagar
}

/**
 * V-0037: el pago de una orden entregada queda retenido unos días hábiles (el retracto). No se esperan:
 * `manage.py e2e_vence_la_retencion` pone hoy la fecha en que se libera y corre la tarea programada que lo libera.
 */
export function venceLaRetencion(orden: string): number {
  const salida = execFileSync(PYTHON, ['manage.py', 'e2e_vence_la_retencion', '--orden', orden], {
    cwd: BACKEND,
    encoding: 'utf8',
  })
  const json = salida.split('\n').find((linea) => linea.startsWith('{"por_pagar"'))
  if (!json) throw new Error(`e2e_vence_la_retencion no respondió:\n${salida}`)
  return (JSON.parse(json) as { por_pagar: number }).por_pagar
}

export interface CompraDePrueba {
  participante: string
  /** Código de ingreso de la sesión del piloto. */
  codigo: string
  obra: { id: string; title: string }
}

/**
 * V-0037, I: una sesión del piloto en la web con la T5 en curso y su obra de prueba. `manage.py e2e_compra_de_prueba`
 * crea la sesión como lo hace la consola y la enlaza a una cuenta nueva que usa [clave].
 */
export function compraDePrueba(clave: string): CompraDePrueba {
  const salida = execFileSync(PYTHON, ['manage.py', 'e2e_compra_de_prueba', '--clave', clave], {
    cwd: BACKEND,
    encoding: 'utf8',
  })
  const json = salida.split('\n').find((linea) => linea.startsWith('{"participante"'))
  if (!json) throw new Error(`e2e_compra_de_prueba no devolvió el escenario:\n${salida}`)
  return JSON.parse(json) as CompraDePrueba
}
