/**
 * El navegador deja de medir el LCP en cuanto la persona toca, desplaza o teclea. Antes de eso no se anima nada que
 * ya esté en pantalla: un elemento transparente no cuenta como pintado y retrasaría el LCP de la primera carga.
 */
let hubo = false

const EVENTOS = ['pointerdown', 'keydown', 'wheel', 'touchstart', 'scroll'] as const

function marcar() {
  hubo = true
  for (const tipo of EVENTOS) window.removeEventListener(tipo, marcar, true)
}

for (const tipo of EVENTOS) window.addEventListener(tipo, marcar, { capture: true, passive: true })

export function huboInteraccion() {
  return hubo
}
