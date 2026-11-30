import { describe, expect, it } from 'vitest'

import { optimizeImage, optimizedSrcSet } from './cloudinary'

const BASE = 'https://res.cloudinary.com/demo'

describe('optimizeImage', () => {
  it('pide formato y calidad automáticos y el ancho dado, con o sin /image/upload/ en la URL', () => {
    expect(optimizeImage(`${BASE}/artworks/covers/mar`, 800)).toBe(`${BASE}/image/upload/f_auto,q_auto,w_800/artworks/covers/mar`)
    expect(optimizeImage(`${BASE}/image/upload/v1712/artworks/a.jpg`, 600)).toBe(
      `${BASE}/image/upload/f_auto,q_auto,w_600/v1712/artworks/a.jpg`,
    )
  })

  it('no toca lo que ya trae una transformación, los videos, los archivos ni otras URL', () => {
    for (const url of [
      `${BASE}/image/upload/c_fill,h_300/a.jpg`,
      `${BASE}/video/upload/v1/clip.mp4`,
      `${BASE}/raw/upload/v1/doc.pdf`,
      'https://img.test/a.jpg',
      '/carnaval-hero.webp',
    ]) {
      expect(optimizeImage(url, 600)).toBe(url)
    }
  })

  it('optimizedSrcSet ofrece varios anchos de Cloudinary y nada para otras URL', () => {
    expect(optimizedSrcSet(`${BASE}/a`, [400, 800])).toBe(
      `${BASE}/image/upload/f_auto,q_auto,w_400/a 400w, ${BASE}/image/upload/f_auto,q_auto,w_800/a 800w`,
    )
    expect(optimizedSrcSet('https://img.test/a.jpg', [400, 800])).toBeUndefined()
  })
})
