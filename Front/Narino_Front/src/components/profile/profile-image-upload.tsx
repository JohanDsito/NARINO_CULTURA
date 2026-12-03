import { useRef, useState } from 'react'
import { Camera } from 'lucide-react'
import { Button } from '@/components/ui/button'
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card'
import { SUBIDA } from '@/constants/limites'
import { errorDeArchivo, IMAGEN } from '@/utils/archivos'
import { FotoAmpliable } from '@/components/ui/foto-ampliable'

interface ProfileImageUploadProps {
  currentUrl?: string
  name: string
  onUpload: (file: File) => Promise<unknown>
  isPending: boolean
  disabled?: boolean
}

export function ProfileImageUpload({
  currentUrl,
  name,
  onUpload,
  isPending,
  disabled,
}: ProfileImageUploadProps) {
  // La foto elegida y su vista previa viajan juntas: una no existe sin la otra
  const [picked, setPicked] = useState<{ file: File; preview: string } | null>(null)
  // Formato o peso que el backend no aceptaría: se avisa antes de subir y la foto no se elige
  const [error, setError] = useState<string | null>(null)
  const inputRef = useRef<HTMLInputElement>(null)

  const displayUrl = picked?.preview ?? currentUrl ?? null
  const initial = name.charAt(0).toUpperCase()

  const handleFileChange = (e: React.ChangeEvent<HTMLInputElement>) => {
    const f = e.target.files?.[0]
    if (!f) return
    const problema = errorDeArchivo(f, [IMAGEN])
    setError(problema)
    if (problema) {
      e.target.value = ''
      return
    }
    if (picked) URL.revokeObjectURL(picked.preview)
    setPicked({ file: f, preview: URL.createObjectURL(f) })
  }

  const handleSave = async (selected: File) => {
    try {
      await onUpload(selected)
    } catch {
      // Quien sube (la mutación) ya avisa del error; se conserva la foto elegida para reintentar
      return
    }
    setPicked(null)
  }

  const handleCancel = (current: { preview: string }) => {
    URL.revokeObjectURL(current.preview)
    setPicked(null)
    // El input está siempre montado: solo cambia el botón que se muestra
    inputRef.current!.value = ''
  }

  return (
    <Card>
      <CardHeader className="pb-3">
        <CardTitle className="flex items-center gap-2 text-lg">
          <Camera size={18} />
          Foto de perfil
        </CardTitle>
      </CardHeader>
      <CardContent className="flex flex-col items-center gap-4">
        <div className="relative">
          <div className="h-24 w-24 overflow-hidden rounded-full ring-2 ring-border">
            {displayUrl ? (
              // Tocarla la abre en grande; cambiarla sigue siendo el botón de la cámara (V-0034)
              <FotoAmpliable src={displayUrl} nombre={name} className="block h-full w-full">
                <img src={displayUrl} alt={name} className="h-full w-full object-cover" />
              </FotoAmpliable>
            ) : (
              <div className="flex h-full w-full items-center justify-center bg-tierra/10 text-3xl font-bold text-tierra">
                {initial}
              </div>
            )}
          </div>
          <button
            type="button"
            disabled={disabled || isPending}
            onClick={() => inputRef.current?.click()}
            aria-label="Elegir foto"
            className="absolute bottom-0 right-0 flex h-7 w-7 items-center justify-center rounded-full border border-border bg-bg shadow-sm transition-colors hover:bg-bg-subtle disabled:cursor-not-allowed disabled:opacity-50"
          >
            <Camera size={13} />
          </button>
        </div>

        <input
          ref={inputRef}
          type="file"
          accept={IMAGEN.accept}
          className="sr-only"
          onChange={handleFileChange}
        />

        <p className="text-center text-xs text-text-secondary">{SUBIDA.avisoImagen}</p>
        {error && (
          <p role="alert" className="text-center text-xs text-error">
            {error}
          </p>
        )}

        {picked ? (
          <div className="flex w-full gap-2">
            <Button
              type="button"
              className="flex-1 text-sm"
              onClick={() => handleSave(picked.file)}
              disabled={isPending}
            >
              {isPending ? 'Subiendo…' : 'Guardar foto'}
            </Button>
            <Button
              type="button"
              variant="outline"
              className="text-sm"
              onClick={() => handleCancel(picked)}
              disabled={isPending}
            >
              Cancelar
            </Button>
          </div>
        ) : (
          <Button
            type="button"
            variant="outline"
            className="w-full text-sm"
            disabled={disabled || isPending}
            onClick={() => inputRef.current?.click()}
          >
            Cambiar foto
          </Button>
        )}
      </CardContent>
    </Card>
  )
}
