import { describe, expect, it } from 'vitest'

import { isHttpUrl } from '@/utils/safeUrl'

describe('isHttpUrl', () => {
  it.each(['https://tuboleta.com/x', 'http://entradas.co', 'https://www.eticket.com.co/evento?id=3'])('acepta %s', (url) => {
    expect(isHttpUrl(url)).toBe(true)
  })

  it.each(['javascript:alert(1)', 'data:text/html,hola', 'ftp://archivos.co/a', 'intent://x#Intent;end', 'https://localhost', 'esto no es url', ''])(
    'rechaza %s',
    (url) => {
      expect(isHttpUrl(url)).toBe(false)
    },
  )
})
