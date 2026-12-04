import { describe, it, expect, beforeEach, vi } from 'vitest'
import { render, screen, within } from '@testing-library/react'
import { MemoryRouter, RouterProvider, createMemoryRouter } from 'react-router-dom'

import { router } from '@/router'
import { useAuthStore } from '@/store/authStore'
import PrivacyPage from '@/pages/privacy/PrivacyPage'
import { PRIVACY_EMAIL, PRIVACY_HIGHLIGHTS, PRIVACY_SECTIONS } from '@/pages/privacy/privacy-policy-content'

// Solo se aísla el marco de la aplicación (barra, pie): la página y la tabla de rutas son las reales.
vi.mock('@/components/layout/app-layout', async () => {
  const { Outlet } = await import('react-router-dom')
  return { AppLayout: () => <Outlet /> }
})

const scrollIntoView = vi.fn()

function renderPage(entry = '/privacidad') {
  return render(
    <MemoryRouter initialEntries={[entry]}>
      <PrivacyPage />
    </MemoryRouter>,
  )
}

describe('PrivacyPage', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    Element.prototype.scrollIntoView = scrollIntoView
    useAuthStore.getState().logout()
  })

  it('abre en /privacidad sin iniciar sesión (URL pública para Google Play)', async () => {
    expect(useAuthStore.getState().isAuthenticated).toBe(false)

    const memory = createMemoryRouter(router.routes, { initialEntries: ['/privacidad'] })
    render(<RouterProvider router={memory} />)

    expect(await screen.findByRole('heading', { level: 1, name: 'Política de Privacidad' })).toBeInTheDocument()
    expect(screen.queryByText(/inicia sesión para/i)).not.toBeInTheDocument()
  })

  it('baja a la sección de eliminar la cuenta con /privacidad#eliminar-cuenta', async () => {
    const memory = createMemoryRouter(router.routes, { initialEntries: ['/privacidad#eliminar-cuenta'] })
    render(<RouterProvider router={memory} />)

    const section = await screen.findByRole('region', { name: /Eliminación de la Cuenta/ })
    expect(section).toHaveAttribute('id', 'eliminar-cuenta')
    expect(section).toHaveClass('scroll-mt-20')
    expect(scrollIntoView).toHaveBeenCalledTimes(1)
    expect(scrollIntoView.mock.contexts[0]).toBe(section)
  })

  it('no se desplaza si no hay ancla o si la ancla no existe', () => {
    renderPage('/privacidad')
    renderPage('/privacidad#no-existe')

    expect(scrollIntoView).not.toHaveBeenCalled()
  })

  it('dice que el servidor exige la aceptación y qué constancia guarda', () => {
    renderPage()

    const texto = screen.getByText(/el servidor no crea la cuenta si no recibe esa aceptación/)
    expect(texto).toHaveTextContent('aparte de la de los Términos y condiciones')
    expect(texto).toHaveTextContent('la versión de cada documento que aceptaste y la fecha y hora de la aceptación')
    expect(texto).toHaveTextContent('Al pagar, la orden guarda la versión de los Términos que aceptaste.')
    // V-0037 (G): una versión nueva se acepta al entrar; sin aceptarla se navega, pero no se compra ni se vende
    expect(screen.getByText(/^Si publicamos una versión nueva, al entrar te pedimos aceptarla/)).toHaveTextContent(
      'no comprar, pujar, publicar obras ni entregar tus ventas hasta hacerlo',
    )
  })

  it('1.7: los datos de entrega, quién los ve, los reclamos y las devoluciones', () => {
    renderPage()

    const seccion = screen.getByRole('region', { name: /Datos Recolectados y Finalidades/ })
    expect(within(seccion).getByText('Datos de Entrega')).toBeInTheDocument()
    expect(within(seccion).getByText(/^Compradores: «Mis direcciones» guarda/)).toHaveTextContent(
      'Al pagar, la orden guarda una copia de la dirección elegida.',
    )
    expect(within(seccion).getByText(/^Artistas: «Envíos» guarda/)).toHaveTextContent(
      'El punto de entrega lo ve solo quien ya pagó una obra tuya para recogerla.',
    )
    expect(within(seccion).getByText(/^Quién ve tu dirección de entrega/)).toHaveTextContent(
      'solo mientras prepara y entrega tu pedido',
    )
    expect(within(seccion).getByText(/^Reclamos: si usas «Tengo un problema»/)).toHaveTextContent(
      'Los ven tú, el artista de esa venta y la administración, y se conservan con la orden.',
    )
    expect(within(seccion).getByText(/^Devoluciones: en un retracto/)).toBeInTheDocument()
    const terceros = screen.getByRole('region', { name: /Transferencia a Terceros/ })
    expect(within(terceros).getByText(/^Transportadoras/)).toHaveTextContent('La Plataforma no se los envía directamente.')
    expect(within(terceros).getByText(/^Comprador que presenta una queja/)).toHaveTextContent('art. 53 de la Ley 1480')
    const conservacion = screen.getByRole('region', { name: /Tiempo de Conservación/ })
    expect(within(conservacion).getByText(/^La copia de la dirección, el envío y los reclamos/)).toBeInTheDocument()
  })

  it('#520: no expone detalles técnicos de la configuración (algoritmos, framework, protocolos ni cifras de límites)', () => {
    const texto = JSON.stringify([PRIVACY_HIGHLIGHTS, PRIVACY_SECTIONS])
    for (const termino of ['JWT', 'HS256', 'Argon2', 'ORM', 'Django', 'SMTP', 'HTTPS', 'TLS', 'SQL']) {
      expect(texto, termino).not.toMatch(new RegExp(`\\b${termino}\\b`))
    }
    expect(texto).not.toMatch(/intentos por (minuto|hora)|solicitudes por hora|el acceso dura/)
    renderPage()
    expect(screen.getByText(/^Tu contraseña se guarda protegida de forma irreversible/)).toBeInTheDocument()
  })

  it('muestra la versión 1.7 y su fecha', () => {
    renderPage()

    expect(screen.getByText(/Versión 1\.7 · 4 de diciembre de 2026/)).toBeInTheDocument()
    expect(screen.queryByText(/Versión 1\.[123456]/)).not.toBeInTheDocument()
  })

  it('#512: dice qué contacto y qué redes se muestran en público, dónde y cuándo', () => {
    renderPage()

    const redes = screen.getByText(/^Contacto y redes \(opcional\)/)
    expect(redes).toHaveTextContent('apagado por defecto')
    expect(redes).toHaveTextContent('junto a los eventos que organizas')
    // #518: solo los agregan quienes los publican
    expect(redes).toHaveTextContent('Solo los agregan el gestor cultural y el artista')
    expect(redes).toHaveTextContent('si tu cuenta pasa a uno de esos roles, se borran')
    const telefono = screen.getByText(/^Teléfono \(opcional\)/)
    expect(telefono).toHaveTextContent('Mostrar mi contacto y mis enlaces en público')
    expect(telefono).toHaveTextContent('si eres comprador o administrador, no se muestra en público')
  })

  it('explica los datos de pago de los artistas: para qué, quién los ve, cuánto se conservan y qué se borra', () => {
    renderPage()

    expect(screen.getByText(/^Datos de pago \(artistas\): el titular/)).toHaveTextContent('Solo se usan para transferirte ese dinero')
    expect(screen.getByText(/^Liquidaciones \(artistas\)/)).toBeInTheDocument()
    expect(screen.getByText(/^Tus datos de pago se conservan mientras tengas la cuenta/)).toBeInTheDocument()
    expect(screen.getByText(/^Entidad financiera de la transferencia/)).toBeInTheDocument()
    expect(screen.getByText(/^Tus datos de pago \(titular, documento/)).toBeInTheDocument()
    expect(screen.getByText(/^Las liquidaciones de tus ventas, hasta 10 años/)).toBeInTheDocument()
  })

  it('resume lo esencial, incluida la eliminación de la cuenta', () => {
    renderPage()

    const esencial = screen.getByRole('region', { name: 'Lo esencial' })
    expect(within(esencial).getByText(/Puedes eliminar tu cuenta desde la app o la web/)).toBeInTheDocument()
    expect(within(esencial).getByText(/NO vende ni alquila datos personales/)).toBeInTheDocument()
  })

  it('muestra la eliminación de cuenta como sección 10 y el contacto como 11', () => {
    renderPage()

    expect(screen.getByRole('heading', { name: '10. Eliminación de la Cuenta' })).toBeInTheDocument()
    expect(screen.getByRole('heading', { name: '11. Contacto' })).toBeInTheDocument()
  })

  it('explica cómo eliminar la cuenta desde la app, la web y fuera de ellas', () => {
    renderPage()

    const seccion = screen.getByRole('region', { name: /Eliminación de la Cuenta/ })
    expect(within(seccion).getByText('App: Perfil → Configuración → Eliminar cuenta.')).toBeInTheDocument()
    expect(within(seccion).getByText('Web: Perfil → Zona de peligro → Eliminar mi cuenta.')).toBeInTheDocument()
    expect(within(seccion).getByText('Si no puedes entrar a tu cuenta')).toBeInTheDocument()
    expect(within(seccion).getByText(/Plazo de respuesta: 15 días hábiles/)).toHaveTextContent(PRIVACY_EMAIL)
    expect(within(seccion).getByText(/Puedes eliminar tu cuenta aunque tengas obras vendidas/)).toBeInTheDocument()
    expect(within(seccion).queryByText(/desactivaremos/)).not.toBeInTheDocument()
    expect(within(seccion).getByText(/La eliminación se rechaza mientras tengas ventas o compras sin entregar/)).toHaveTextContent(
      'un pago en curso, un reclamo abierto, una subasta activa o que vas ganando, o una subasta ganada sin pagar',
    )
    expect(within(seccion).getByText('«Mis direcciones» y tus «Envíos».')).toBeInTheDocument()
  })

  it('lista todo lo que se borra en cascada y los archivos', () => {
    renderPage()

    const seccion = screen.getByRole('region', { name: /Eliminación de la Cuenta/ })
    for (const texto of [
      /Los eventos que organizaste/,
      /Tus pujas en subastas de otras personas/,
      /Tu perfil de músico/,
      /Tus favoritos, tu carrito y tus notificaciones/,
      /también se borran del almacenamiento de archivos/,
      /Los eventos que organizaste, con su afiche/,
    ]) {
      expect(within(seccion).getByText(texto)).toBeInTheDocument()
    }
  })

  it('dice que el registro de notificaciones se conserva sin correo ni nombre', () => {
    renderPage()

    expect(screen.getByText(/registro técnico de envíos de notificaciones, sin tu correo ni tu nombre/)).toBeInTheDocument()
    expect(screen.queryByText(/registro técnico de envíos de notificaciones, sin asociarse/)).not.toBeInTheDocument()
  })

  it('explica que las órdenes de compra y la respuesta de Wompi se conservan', () => {
    renderPage()

    expect(screen.queryByText(/Las órdenes de compra NO se borran/)).not.toBeInTheDocument()
    expect(screen.getByText(/se conservan hasta 10 años, como soporte contable y comercial \(art\. 60 del Código de Comercio/)).toBeInTheDocument()
    expect(screen.getByText(/Si eres artista y eliminas tu cuenta, tus ventas se conservan/)).toBeInTheDocument()
    expect(screen.getAllByText(/hasta cumplir 1 año/)).toHaveLength(2)
    expect(screen.getByText(/envíos de notificaciones se conserva 1 año/)).toBeInTheDocument()
    expect(screen.getByText(/La respuesta de Wompi de cada pago \(incluido tu correo\)/)).toBeInTheDocument()
    expect(screen.getByText(/Sí guarda la respuesta completa que Wompi envía de cada pago/)).toBeInTheDocument()
  })

  it('lista los terceros: Groq, Gemini, Cloudinary, Wompi, Resend y OpenStreetMap', () => {
    renderPage()

    expect(screen.getByText(/Proveedores de IA \(Groq y Google Gemini/)).toBeInTheDocument()
    expect(screen.getByText(/Almacenamiento de archivos \(Cloudinary\)/)).toBeInTheDocument()
    expect(screen.getByText(/Proveedor de correo \(Resend/)).toBeInTheDocument()
    expect(screen.getByText(/Pasarela de pagos \(Wompi\)/)).toBeInTheDocument()
    expect(screen.getByText(/Mapa de eventos en la app \(OpenStreetMap\)/)).toHaveTextContent('dirección IP')
    expect(screen.getByText(/los videos de músicos se muestran incrustados desde YouTube/)).toHaveTextContent('en su modo de privacidad mejorada')
    expect(screen.getByText(/Tipografía de la app \(Google Fonts\)/)).toHaveTextContent('dirección IP')
    expect(screen.getByText(/Almacenamiento de archivos \(Cloudinary\)/)).toHaveTextContent('afiches de eventos')
    expect(screen.getByText(/El contenido enviado se procesa bajo las condiciones del proveedor de IA/)).toHaveTextContent('capa gratuita de Gemini API')
    expect(screen.getByText(/La Plataforma no adjunta deliberadamente tu nombre/)).toHaveTextContent('si los escribes en el texto')
  })


  it('declara los archivos de músicos y la dirección IP del registro de seguridad', () => {
    renderPage()

    expect(screen.getByText(/Perfil musical \(músicos\): foto de perfil/)).toHaveTextContent('audio y miniatura')
    expect(screen.getByText(/Dirección IP: en un registro de seguridad/)).toBeInTheDocument()
  })

  it('no ofrece el asistente de IA como canal para ejercer derechos', () => {
    renderPage()

    const canales = screen.getByRole('region', { name: /Canales para Ejercer tus Derechos/ })
    expect(within(canales).queryByText(/Chat de soporte/)).not.toBeInTheDocument()
    expect(within(canales).getByText(/Eliminar tu cuenta: en la app/)).toBeInTheDocument()
  })

  it('el correo de privacidad es un enlace mailto: en los canales y el contacto', () => {
    renderPage()

    const enlaces = screen.getAllByRole('link', { name: PRIVACY_EMAIL })
    expect(enlaces.length).toBeGreaterThanOrEqual(3)
    for (const enlace of enlaces) expect(enlace).toHaveAttribute('href', `mailto:${PRIVACY_EMAIL}`)

    const contacto = screen.getByRole('region', { name: /Contacto/ })
    expect(within(contacto).getByText(/Correo de privacidad:/)).toHaveTextContent(PRIVACY_EMAIL)
    expect(within(contacto).getByText(/Calle 11 # 6-08/)).toBeInTheDocument()
  })
})
