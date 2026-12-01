import { expect, test } from './fixtures'

const MESES = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre']
const nombre = (d: Date) => `${d.getDate()} de ${MESES[d.getMonth()]} de ${d.getFullYear()}`
const deDia = (iso: string) => {
  const [a, m, d] = iso.split('-').map(Number)
  return new Date(a, m - 1, d)
}

// RNF09 (WCAG 2.1.1): el calendario de eventos se usa solo con el teclado. Una rejilla de WAI-ARIA con un solo día en
// el orden de tabulación; las flechas se mueven entre días y Enter elige el día.
test('el calendario de eventos se recorre y se usa con el teclado', async ({ page }) => {
  await page.goto('/events')
  const rejilla = page.getByRole('grid')
  await expect(rejilla).toBeVisible()

  // Con Tab desde «Mes siguiente» se entra al día elegido, que es el único en el orden de tabulación
  await page.getByRole('button', { name: 'Mes siguiente' }).focus()
  await page.keyboard.press('Tab')
  const foco = page.locator(':focus')
  await expect(rejilla.locator('button[tabindex="0"]')).toHaveCount(1)
  const elegido = deDia((await foco.getAttribute('data-dia'))!)
  await expect(foco).toHaveAccessibleName(new RegExp(`^${nombre(elegido)}`))

  // Inicio lleva al domingo de esa semana y la flecha derecha al lunes
  await page.keyboard.press('Home')
  await page.keyboard.press('ArrowRight')
  const lunes = new Date(elegido)
  lunes.setDate(elegido.getDate() - elegido.getDay() + 1)
  await expect(foco).toHaveAccessibleName(new RegExp(`^${nombre(lunes)}`))

  // Enter lo elige: la lista del día cambia
  await page.keyboard.press('Enter')
  await expect(page.getByRole('heading', { name: `Eventos: ${lunes.getDate()} de ${MESES[lunes.getMonth()]}` })).toBeVisible()
  await expect(page.locator('[role="gridcell"][aria-selected="true"] button')).toHaveAttribute('data-dia', /\d{4}-\d{2}-\d{2}/)
})
