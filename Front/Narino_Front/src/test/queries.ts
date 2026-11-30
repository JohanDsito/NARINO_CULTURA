import { isInaccessible, screen, waitFor } from '@testing-library/react'

// Consultas dirigidas para pruebas de páginas grandes.
//
// `getByRole('button', { name })` revisa la accesibilidad (getComputedStyle sobre todos los ancestros) de CADA botón de la
// página antes de mirar el nombre: en páginas con muchos botones o enlaces tarda segundos y, con la máquina cargada, las
// pruebas se pasaban del tiempo. Estas consultas buscan primero el texto (barato) y suben al elemento interactivo.
// Se siguen usando `getByRole` donde lo que se prueba es el rol (diálogos, títulos principales, formularios), y
// `getByLabelText` para los botones cuyo nombre viene de `aria-label`.
// Igual que `getByRole`, no encuentran lo que está oculto a las tecnologías de apoyo (aria-hidden, hidden, display: none):
// `isInaccessible` solo revisa el elemento encontrado y sus ancestros, no toda la página.

type Name = string | RegExp

/** Los elementos `selector` que contienen ese texto (sin repetir: un título y un botón con el mismo texto no estorban). */
function interactive(selector: string, name: Name): HTMLElement[] {
  const found = screen
    .queryAllByText(name)
    .map((element) => element.closest<HTMLElement>(selector))
    .filter((element): element is HTMLElement => element !== null && !isInaccessible(element))
  return [...new Set(found)]
}

function single(selector: string, name: Name): HTMLElement {
  const found = interactive(selector, name)
  if (found.length !== 1) {
    throw new Error(`Se esperaba un <${selector}> con el texto ${String(name)} y hay ${found.length}`)
  }
  return found[0]
}

/** El botón que contiene ese texto. */
export function getButton(name: Name): HTMLElement {
  return single('button', name)
}

/** Espera el botón que contiene ese texto. */
export function findButton(name: Name): Promise<HTMLElement> {
  return waitFor(() => single('button', name))
}

/** El enlace que contiene ese texto. */
export function getLink(name: Name): HTMLElement {
  return single('a', name)
}
