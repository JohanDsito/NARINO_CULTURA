/** Aviso de error dentro del layout (barra y pie siguen visibles), con el detalle y un botón para recargar. */
export function ErrorFallback({ message, onReload }: { message?: string; onReload: () => void }) {
  return (
    <div className="flex min-h-[60vh] flex-col items-center justify-center gap-4 px-6 text-center">
      <p className="font-display text-xl font-semibold text-text-primary">Algo salió mal</p>
      <p className="max-w-sm font-body text-sm text-text-muted">
        Ocurrió un error inesperado. Intenta recargar la página.
      </p>
      {message && (
        <pre className="max-w-sm overflow-auto rounded-card border border-border bg-bg-card px-4 py-2 text-left font-mono text-[11px] text-text-muted">
          {message}
        </pre>
      )}
      <button
        onClick={onReload}
        className="rounded-input bg-oro-fill px-4 py-2 font-body text-sm font-medium text-on-oro hover:bg-oro/90 transition-colors"
      >
        Recargar página
      </button>
    </div>
  )
}
