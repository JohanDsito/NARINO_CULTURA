import { readFileSync } from 'node:fs'
import { configDefaults, defineConfig } from 'vitest/config'
import type { Plugin } from 'vite'
import react from '@vitejs/plugin-react'
import path from 'path'
import { DEFAULT_API_BASE_URL } from './src/config/api-default'

/**
 * Abre la conexión con la API (DNS + TLS) mientras se descarga el JavaScript, en vez de esperar a la primera
 * petición. Usa el mismo origen que `src/config/env.ts` (VITE_API_BASE_URL o la API de producción).
 */
function preconnectApi(): Plugin {
  let apiBaseUrl = ''
  return {
    name: 'preconnect-api',
    // config.env ya trae VITE_* del entorno del proceso y de los .env del modo en curso (--mode, envDir)
    configResolved(config) {
      apiBaseUrl = String(config.env.VITE_API_BASE_URL ?? '')
    },
    transformIndexHtml(html) {
      const raw = apiBaseUrl || DEFAULT_API_BASE_URL
      try {
        const origin = new URL(raw).origin
        return html.replace('</title>', `</title>
    <link rel="preconnect" href="${origin}" crossorigin />`)
      } catch {
        return html
      }
    },
  }
}

// Versión de la web (la misma de la release y del APK): la muestra «Descarga la app»
/**
 * Precarga la fuente Inter (subconjunto latino) desde el HTML. Sin esto el navegador solo la descubre al dibujar el
 * primer texto, y a veces eso ocurre después de descargar el chunk de la página: el texto (el LCP de varias páginas)
 * queda esperando a JS y a la fuente en cadena. El nombre lleva el hash del build, por eso se busca en el bundle.
 */
function preloadFont(): Plugin {
  return {
    name: 'preload-font',
    apply: 'build',
    transformIndexHtml: {
      order: 'post',
      handler(_html, ctx) {
        const font = Object.keys(ctx.bundle ?? {}).find((file) => /inter-latin-wght-normal-[^/]+\.woff2$/.test(file))
        // Si cambia el paquete de la fuente, el build falla en vez de quedar sin precarga sin que nadie lo note
        if (!font) throw new Error('preload-font: no se encontró inter-latin-wght-normal-*.woff2 en el bundle')
        return [
          {
            tag: 'link',
            attrs: { rel: 'preload', as: 'font', type: 'font/woff2', crossorigin: true, href: `/${font}` },
            injectTo: 'head',
          },
        ]
      },
    },
  }
}

const appVersion = (JSON.parse(readFileSync(new URL('./package.json', import.meta.url), 'utf-8')) as { version: string })
  .version

export default defineConfig({
  plugins: [react(), preconnectApi(), preloadFont()],
  define: { __APP_VERSION__: JSON.stringify(appVersion) },
  resolve: {
    alias: {
      '@': path.resolve(__dirname, './src'),
    },
  },
  build: {
    rollupOptions: {
      output: {
        manualChunks(id) {
          // Solo el núcleo de React va al chunk de arranque. Un includes('node_modules/react') también
          // capturaba react-hook-form, react-icons, react-day-picker…, y los metía en la carga inicial.
          if (/node_modules\/(react|react-dom|scheduler|react-router|react-router-dom)\//.test(id)) {
            return 'vendor'
          }
          if (id.includes('node_modules/@tanstack/react-query')) {
            return 'query'
          }
          // recharts y sus dependencias (d3-*, victory-vendor…) quedan al ser importados solo por la
          // analítica del artista (lazy); sin chunk manual para que no se arrastren al inicio.
        },
      },
    },
  },

  test: {
    globals: true,
    // e2e/ son pruebas de Playwright: las corre `npm run e2e`, no Vitest
    exclude: [...configDefaults.exclude, 'e2e/**'],
    environment: 'jsdom',
    env: {
      VITE_API_BASE_URL: 'https://narinocultura-production.up.railway.app/api/v1',
    },

    setupFiles: './src/test/setup.ts',
    // userEvent escribe carácter por carácter; en máquinas lentas 5 s no alcanza
    testTimeout: 20_000,
    // Los beforeAll que precargan módulos lazy compilan con Vite la primera vez: con la cobertura y toda la suite en
    // paralelo, los 10 s por defecto no alcanzaban (falló la carga de las recomendaciones del inicio, no la página)
    hookTimeout: 30_000,

    coverage: {
      provider: 'v8',
      reporter: ['text', 'html'],
      // Sin `include`, v8 solo mide los archivos que alguna prueba importa y las páginas sin
      // pruebas quedarían fuera del porcentaje: se mide todo el código de la app.
      include: ['src/**/*.{ts,tsx}'],
      // El reporte también se genera si alguna prueba falla: así se ve qué falta aunque la corrida no pase
      reportOnFailure: true,
      // La CI corre `npm run test:coverage`: si una línea, rama o función de la app queda sin probar, falla
      thresholds: { 100: true },
      exclude: [
        // Arranque de la app (createRoot sobre #root): no hay lógica que probar, lo cubren las pruebas e2e
        'src/main.tsx',
        // Declaraciones de tipos: no generan código ejecutable
        'src/**/*.d.ts',
        // Infraestructura de pruebas, no código de la app
        'src/test/**',
        'src/**/*.test.{ts,tsx}',
      ],
    },
  },
})







