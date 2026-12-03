/** El id de un video de YouTube a partir de su enlace (watch, youtu.be, embed o v/); null si no es de YouTube. */
export function youtubeId(url: string | null | undefined): string | null {
  return url?.match(/(?:youtu\.be\/|youtube\.com\/(?:watch\?v=|embed\/|v\/))([^&?/]+)/)?.[1] ?? null
}
