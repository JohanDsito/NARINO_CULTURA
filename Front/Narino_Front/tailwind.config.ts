import type { Config } from 'tailwindcss'

/**
 * Design system "Carnaval": los colores viven como variables CSS en `src/index.css` (modo claro y `.dark`).
 * Se envuelven en `color-mix` para que Tailwind pueda aplicar opacidad (`bg-azul/10`, `border-error/30`, ...).
 */
const token = (name: string) =>
  `color-mix(in srgb, var(--${name}) calc(<alpha-value> * 100%), transparent)`

/** Cada acento: tinta (texto), relleno, texto encima del relleno y tinte. */
const accent = (name: string) => ({
  [name]: token(name),
  [`${name}-fill`]: token(`${name}-fill`),
  [`on-${name}`]: token(`on-${name}`),
  [`${name}-tint`]: token(`${name}-tint`),
})

export default {
  darkMode: 'class',
  content: ['./index.html', './src/**/*.{ts,tsx}'],
  theme: {
    extend: {
      fontFamily: {
        display: ['Inter Variable', 'Inter Fallback', 'system-ui', 'sans-serif'],
        body: ['Inter Variable', 'Inter Fallback', 'system-ui', 'sans-serif'],
        accent: ['Inter Variable', 'Inter Fallback', 'system-ui', 'sans-serif'],
      },
      colors: {
        bg: token('bg'),
        'bg-card': token('bg-card'),
        'bg-subtle': token('bg-subtle'),
        border: token('border'),
        'border-strong': token('border-strong'),

        ...accent('azul'),
        ...accent('tomate'),
        ...accent('naranja'),
        ...accent('oro'),
        ...accent('magenta'),
        ...accent('verde'),

        // Alias de los tokens anteriores (ver index.css)
        tierra: token('tierra'),
        'tierra-light': token('tierra-light'),
        'tierra-pale': token('tierra-pale'),
        'on-tierra': token('on-tierra'),

        volcan: token('volcan'),
        'volcan-mid': token('volcan-mid'),

        'oro-light': token('oro-light'),
        'oro-pale': token('oro-pale'),

        selva: token('selva'),
        'selva-light': token('selva-light'),
        'selva-pale': token('selva-pale'),

        indigo: token('indigo'),
        'indigo-light': token('indigo-light'),
        'indigo-pale': token('indigo-pale'),

        error: token('error'),
        success: token('success'),

        text: {
          primary: token('text-primary'),
          secondary: token('text-secondary'),
          muted: token('text-muted'),
        },
      },
      // `border` sin color usa el borde del tema (antes caía en el gris de Tailwind, muy claro en oscuro)
      borderColor: {
        DEFAULT: token('border'),
      },
      borderRadius: {
        card: '22px',
        'card-lg': '22px',
        btn: '9999px',
        tag: '9999px',
        input: '14px',
      },
      boxShadow: {
        card: 'var(--shadow-card)',
      },
      transitionTimingFunction: {
        smooth: 'cubic-bezier(0.4, 0, 0.2, 1)',
        spring: 'cubic-bezier(0.34, 1.56, 0.64, 1)',
      },
      // Movimiento (V-0011): solo transform y opacity, más colores y sombra en hover. Nunca medidas ni posición.
      transitionDuration: {
        rapida: '150ms',
        base: '250ms',
        lenta: '400ms',
      },
      transitionProperty: {
        interactiva: 'color, background-color, border-color, text-decoration-color, fill, stroke, box-shadow, transform, opacity',
      },
      keyframes: {
        // Entrada de contenido: un desplazamiento corto. Hay dos copias para poder reiniciarla al cambiar de página
        // alternando el nombre, sin volver a montar el contenido.
        aparecer: { from: { opacity: '0', transform: 'translateY(8px)' }, to: { opacity: '1', transform: 'none' } },
        'aparecer-otra': { from: { opacity: '0', transform: 'translateY(8px)' }, to: { opacity: '1', transform: 'none' } },
        escalar: { from: { opacity: '0', transform: 'scale(0.96)' }, to: { opacity: '1', transform: 'none' } },
        fundido: { from: { opacity: '0' }, to: { opacity: '1' } },
        brillo: { '0%, 100%': { opacity: '1' }, '50%': { opacity: '0.55' } },
        pulso: { '0%, 100%': { transform: 'scale(1)' }, '45%': { transform: 'scale(1.25)' } },
        // Avanza rápido y se frena cerca del final: la barra nunca «termina» hasta que llega la página
        progreso: { from: { transform: 'scaleX(0)' }, to: { transform: 'scaleX(0.9)' } },
      },
      // `backwards`: el primer cuadro se aplica durante el retraso, y al terminar no queda fijo ningún transform (así
      // el hover de las tarjetas sigue funcionando)
      animation: {
        aparecer: 'aparecer 250ms cubic-bezier(0.4, 0, 0.2, 1) backwards',
        'aparecer-otra': 'aparecer-otra 250ms cubic-bezier(0.4, 0, 0.2, 1) backwards',
        escalar: 'escalar 200ms cubic-bezier(0.34, 1.56, 0.64, 1) backwards',
        fundido: 'fundido 200ms cubic-bezier(0.4, 0, 0.2, 1) backwards',
        brillo: 'brillo 1.6s ease-in-out infinite',
        pulso: 'pulso 400ms cubic-bezier(0.34, 1.56, 0.64, 1)',
        progreso: 'progreso 4s cubic-bezier(0.1, 0.7, 0.3, 1) forwards',
      },
    },
  },
  plugins: [],
} satisfies Config
