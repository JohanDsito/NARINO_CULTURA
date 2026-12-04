import { BUYER, DEMO_PASSWORD, unico } from './support/config'
import { expect, iniciarSesion, test } from './fixtures'

test.describe('Registro e inicio de sesión', () => {
  test('una persona se registra y no entra hasta verificar su correo', async ({ page }) => {
    const email = `${unico('nueva').replace(/\s+/g, '')}@demo.test`

    await page.goto('/register')
    await page.getByLabel('Nombre', { exact: true }).fill('Camila')
    await page.getByLabel('Apellido').fill('Prueba')
    await page.getByLabel('Correo electrónico').fill(email)
    await page.getByLabel('Contraseña', { exact: true }).fill(DEMO_PASSWORD)
    await page.getByLabel('Confirmar contraseña').fill(DEMO_PASSWORD)
    await page.getByRole('checkbox', { name: /Autorizo el tratamiento de mis datos/ }).check()
    await page.getByRole('checkbox', { name: /Acepto los Términos y condiciones/ }).check()
    await page.getByRole('button', { name: 'Crear cuenta' }).click()

    // Con la cuenta creada, la pantalla pide revisar el correo y ofrece reenviar el enlace de verificación
    await expect(page.getByRole('status')).toContainText('Cuenta creada')
    await expect(page.getByRole('button', { name: 'Reenviar correo de verificación' })).toBeVisible()
    await page.getByRole('link', { name: 'Ir a iniciar sesión' }).click()
    await expect(page).toHaveURL(/\/login/)
    // Se espera el botón del login antes de escribir: la URL cambia un instante antes de que se pinte el formulario
    await expect(page.getByRole('button', { name: 'Iniciar sesión' })).toBeVisible()

    // Sin verificar el correo el acceso se rechaza (el enlace llega por correo, que aquí no sale a la red)
    await page.getByLabel('Correo electrónico').fill(email)
    await page.getByLabel('Contraseña', { exact: true }).fill(DEMO_PASSWORD)
    await page.getByRole('button', { name: 'Iniciar sesión' }).click()
    await expect(page.locator('[data-sonner-toast][data-type="error"]')).toBeVisible()
    // El servidor responde email_not_verified: el login ofrece pedir un enlace nuevo
    await expect(page.getByText('Tu correo aún no está verificado. Revisa tu bandeja o pide un enlace nuevo.')).toBeVisible()
    await expect(page.getByRole('button', { name: 'Reenviar correo de verificación' })).toBeVisible()
    await expect(page).toHaveURL(/\/login/)
  })

  test('un usuario verificado inicia sesión y llega al marketplace', async ({ page }) => {
    await iniciarSesion(page, BUYER)
    await expect(page).toHaveURL(/\/marketplace/)
    expect(await page.evaluate(() => localStorage.getItem('auth-storage'))).toContain(BUYER.email)
  })

  test('una contraseña incorrecta no inicia sesión', async ({ page }) => {
    await page.goto('/login')
    await page.getByLabel('Correo electrónico').fill(BUYER.email)
    await page.getByLabel('Contraseña', { exact: true }).fill('Equivocada1!')
    await page.getByRole('button', { name: 'Iniciar sesión' }).click()

    await expect(page.locator('[data-sonner-toast][data-type="error"]')).toBeVisible()
    await expect(page).toHaveURL(/\/login/)
  })

  test('las rutas privadas piden iniciar sesión', async ({ page }) => {
    await page.goto('/orders')
    await expect(page).toHaveURL(/\/login/)
  })
})
