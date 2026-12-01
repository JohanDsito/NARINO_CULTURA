import { useState, type FormEvent } from 'react'
import { Upload } from 'lucide-react'

import type { PortfolioItemPayload } from '@/api/portfolio.api'
import { FormField } from '@/components/forms/form-field'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Textarea } from '@/components/ui/textarea'
import { LARGO } from '@/constants/limites'

import { PORTFOLIO_ACCEPT, portfolioFileError } from './portfolio-file'

/** Formulario para subir una foto o un video a «Fotos y videos». Devuelve `true` si se subió, para limpiarse. */
export function PortfolioUploadForm({
  onSubmit,
  isPending,
}: {
  onSubmit: (payload: Required<PortfolioItemPayload>) => Promise<boolean>
  isPending: boolean
}) {
  // Cambiar la llave vuelve a montar el selector de archivos: así queda vacío después de subir
  const [fileKey, setFileKey] = useState(0)
  const [file, setFile] = useState<File | null>(null)
  const [title, setTitle] = useState('')
  const [description, setDescription] = useState('')
  const [errors, setErrors] = useState<{ file?: string; title?: string }>({})

  const submit = async (e: FormEvent) => {
    e.preventDefault()
    const next = {
      file: file ? (portfolioFileError(file) ?? undefined) : 'Elige una foto o un video.',
      title: title.trim() ? undefined : 'Escribe un título.',
    }
    setErrors(next)
    if (next.file || next.title) return
    const ok = await onSubmit({ file: file!, title: title.trim(), description: description.trim() })
    if (!ok) return
    setFile(null)
    setTitle('')
    setDescription('')
    setFileKey((k) => k + 1)
  }

  return (
    <form onSubmit={submit} noValidate className="space-y-4 rounded-card border border-border bg-bg-card p-5">
      <h2 className="font-display text-lg font-semibold text-text-primary">Subir una foto o un video</h2>
      <FormField
        id="portfolio-file"
        label="Archivo"
        error={errors.file}
        hint="Fotos JPEG, PNG, WebP o HEIC de hasta 10 MB; videos MP4, MOV o WebM de hasta 50 MB."
      >
        <Input
          id="portfolio-file"
          key={fileKey}
          type="file"
          accept={PORTFOLIO_ACCEPT}
          // Un <input type="file"> siempre tiene su lista de archivos; queda vacía si se cancela la elección
          onChange={(e) => setFile(e.target.files![0] ?? null)}
        />
      </FormField>
      <FormField id="portfolio-title" label="Título" error={errors.title}>
        <Input id="portfolio-title" value={title} maxLength={LARGO.tituloPortafolio} onChange={(e) => setTitle(e.target.value)} />
      </FormField>
      <FormField id="portfolio-description" label="Descripción (opcional)">
        <Textarea
          id="portfolio-description"
          value={description}
          maxLength={LARGO.descripcionPortafolio}
          onChange={(e) => setDescription(e.target.value)}
        />
      </FormField>
      <Button type="submit" disabled={isPending} className="gap-2">
        <Upload size={16} aria-hidden />
        {isPending ? 'Subiendo…' : 'Subir'}
      </Button>
    </form>
  )
}
