/** Título de una sección del perfil público, con la línea de color al lado. */
export function SeccionTitulo({ children, color }: { children: string; color: string }) {
  return (
    <div className="flex items-center gap-4 mb-8">
      <h2 className="font-display font-bold text-text-primary whitespace-nowrap" style={{ fontSize: '22px' }}>
        {children}
      </h2>
      <div className="flex-1 h-[2px]" style={{ background: color }} />
    </div>
  )
}
