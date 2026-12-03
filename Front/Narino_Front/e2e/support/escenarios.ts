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
  /** Orden ofrecida al segundo postor. */
  orden: string
}

/**
 * #508: una subasta cuyo ganador no pagó a tiempo, con la obra ofrecida a quien hizo la segunda mejor puja.
 * Las 48 horas no se esperan: `manage.py e2e_subasta_sin_pagar` cierra la subasta y vence el plazo con las
 * mismas tareas programadas de producción. Las tres cuentas son nuevas y usan [clave].
 */
export function subastaSinPagar(clave: string): SubastaSinPagar {
  const salida = execFileSync(PYTHON, ['manage.py', 'e2e_subasta_sin_pagar', '--clave', clave], {
    cwd: BACKEND,
    encoding: 'utf8',
  })
  const json = salida.split('\n').find((linea) => linea.startsWith('{"artista"'))
  if (!json) throw new Error(`e2e_subasta_sin_pagar no devolvió el escenario:\n${salida}`)
  return JSON.parse(json) as SubastaSinPagar
}
