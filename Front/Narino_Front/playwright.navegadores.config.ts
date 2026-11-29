import { defineConfig, devices, type Project } from '@playwright/test'

import base from './playwright.config'

// Las mismas pruebas end-to-end en varios motores de navegador (RNF11): Chromium (Chrome), Firefox y WebKit (Safari).
// Edge usa el motor de Chromium; se agrega con E2E_EDGE=1 en equipos que lo tengan instalado.
// Uso: npx playwright install chromium firefox webkit && npm run e2e:navegadores
const proyectos: Project[] = [
  { name: 'chromium', use: { ...devices['Desktop Chrome'] } },
  { name: 'firefox', use: { ...devices['Desktop Firefox'] } },
  { name: 'webkit', use: { ...devices['Desktop Safari'] } },
]
if (process.env.E2E_EDGE) proyectos.push({ name: 'msedge', use: { ...devices['Desktop Edge'], channel: 'msedge' } })

export default defineConfig({
  ...base,
  reporter: [['list'], ['html', { open: 'never', outputFolder: 'playwright-report-navegadores' }]],
  outputDir: 'test-results-navegadores',
  projects: proyectos,
})
