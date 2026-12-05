import { Outlet, ScrollRestoration } from 'react-router-dom'

import { Navbar } from '@/components/layout/navbar'
import { Footer } from '@/components/layout/footer'
import { ErrorBoundary } from '@/components/layout/error-boundary'
import { ChatbotWidget } from '@/components/ai/chatbot-widget'
import { BarraProgreso } from '@/components/layout/barra-progreso'
import { TransicionRuta } from '@/components/layout/transicion-ruta'
import { usePrecargaAlIntentar } from '@/components/layout/precarga-al-intentar'
import { PilotBanner } from '@/components/pilot/pilot-banner'
import { AceptacionLegal } from '@/components/legal/aceptacion-legal'

export function AppLayout() {
  usePrecargaAlIntentar()
  return (
    <div className="flex min-h-screen flex-col">
      {/* Cada página nueva empieza arriba, de un salto (sin desplazamiento suave), y al volver atrás recupera su
          posición */}
      <ScrollRestoration />
      <BarraProgreso />
      <Navbar />
      {/* El encabezado es fijo y cada página ya deja su espacio arriba: main reserva una pantalla entera para que el
          pie nunca suba mientras llega el contenido */}
      <main className="min-h-[100dvh] flex-1">
        <ErrorBoundary>
          <TransicionRuta>
            <Outlet />
          </TransicionRuta>
        </ErrorBoundary>
      </main>
      <Footer />
      {/* Prueba piloto guiada: la franja queda pegada abajo en todas las páginas */}
      <PilotBanner />
      <ChatbotWidget />
      {/* V-0037 (G): «Actualizamos los términos y la política», en cualquier página */}
      <AceptacionLegal />
    </div>
  )
}
