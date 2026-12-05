import { Download, Smartphone } from 'lucide-react'

import { PageShell } from '@/components/layout/page-shell'
import { Button } from '@/components/ui/button'
import { Card } from '@/components/ui/card'
import { ANDROID_MIN, APK_URL } from '@/constants/app-download'

const PASOS = [
  'Toca «Descargar APK» y espera a que termine la descarga.',
  'Si el teléfono lo pide, permite que tu navegador instale apps de origen desconocido: aparece un aviso que lleva a los ajustes.',
  'Abre el archivo descargado y toca «Instalar».',
]

/** «Descarga la app» (V-0010): la app es solo para Android y se instala como APK; no está en Google Play ni en iOS. */
export default function AppDownloadPage() {
  return (
    <div className="min-h-screen pt-16">
      <PageShell
        title="Descarga la app"
        subtitle="Nariño Cultura en tu teléfono Android: el catálogo, las subastas, los eventos y la música."
      >
        <div className="grid items-start gap-5 md:grid-cols-[1.2fr_1fr]">
          <Card className="flex flex-col gap-4 p-6">
            <div className="flex items-center gap-3">
              <Smartphone size={28} className="text-azul" aria-hidden />
              <div>
                <p className="font-display text-lg font-bold text-text-primary">App para Android</p>
                <p className="text-sm text-text-secondary">
                  Para Android {ANDROID_MIN} o superior · Versión {__APP_VERSION__}
                </p>
              </div>
            </div>
            <Button asChild className="w-full gap-2 sm:w-auto sm:self-start">
              <a href={APK_URL}>
                <Download size={16} aria-hidden />
                Descargar APK
              </a>
            </Button>
            <div>
              <h2 className="mb-2 font-display text-base font-semibold text-text-primary">Cómo instalarla</h2>
              <ol className="list-decimal space-y-1 pl-5 text-sm text-text-secondary">
                {PASOS.map((paso) => (
                  <li key={paso}>{paso}</li>
                ))}
              </ol>
            </div>
          </Card>

          <Card className="flex flex-col gap-2 p-6">
            <h2 className="font-display text-base font-semibold text-text-primary">¿Y en iPhone?</h2>
            <p className="text-sm text-text-secondary">
              No hay versión para iOS y la app no está en Google Play: se instala solo con este archivo. En un iPhone
              puedes usar Nariño Cultura desde el navegador, en esta misma web.
            </p>
          </Card>
        </div>
      </PageShell>
    </div>
  )
}
