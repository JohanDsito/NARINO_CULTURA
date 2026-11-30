/** Signo de la marca: la "N" blanca sobre el degradado naranja → magenta. Igual que `NcBrandMark` de la app. */
export function BrandMark({ size = 32 }: { size?: number }) {
  return (
    <span
      aria-hidden
      className="nc-brand inline-flex items-center justify-center font-extrabold leading-none text-white"
      style={{ width: size, height: size, borderRadius: (size * 10) / 34, fontSize: size * 0.5 }}
    >
      N
    </span>
  )
}
