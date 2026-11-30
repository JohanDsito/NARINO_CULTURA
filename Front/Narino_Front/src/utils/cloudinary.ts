// Imágenes de Cloudinary con el tamaño y el formato que se muestran: Cloudinary entrega WebP o AVIF según el navegador
// (f_auto), con calidad automática (q_auto) y al ancho pedido. Una foto de obra baja de unos 200 KB a unos 70 KB.
const CLOUDINARY = /^https:\/\/res\.cloudinary\.com\/([^/]+)\/(?:image\/upload\/)?(.+)$/
// Un primer segmento como "f_auto,w_800" o "c_fill,h_300" ya es una transformación: no se agrega otra
const TRANSFORMATION = /^[a-z]{1,2}_[^/]*$/

/** URL optimizada de una imagen de Cloudinary; cualquier otra URL se devuelve igual. */
export function optimizeImage(url: string, width: number): string {
  const match = CLOUDINARY.exec(url)
  if (!match) return url
  const [, cloud, path] = match
  if (path.startsWith('video/') || path.startsWith('raw/') || TRANSFORMATION.test(path.split('/')[0])) return url
  return `https://res.cloudinary.com/${cloud}/image/upload/f_auto,q_auto,w_${width}/${path}`
}
