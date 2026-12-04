# Evidencias de V-0035 (B2): la web con cada rol

Las sacó C el 2026-12-03. Usó la web local con `seed_demo` sobre `develop`, que ya traía #539 a #543, y un artista con
perfil musical de demostración, que solo existe en la base local (`herramientas/am_demo.py`).

## Qué hay
- **`web/rutas/<rol>/*.jpg` y `web/rutas/resultado.json`:** cada ruta de la web con cada rol, 36 rutas × 6 perfiles.
  - El JSON dice, para cada combinación:
    - adónde llegó la persona;
    - si vio el aviso «Esa página no está disponible para tu cuenta.»;
    - si la barra mostraba el carrito y los favoritos;
    - si eso es lo que dice la matriz.
  - Resultado: 216 de 216 como la matriz.
- **`web/funcional/<rol>/*.jpg` y `web/funcional/funcional.json`:** las comprobaciones de campos con cada rol.
  - Un solo teléfono, que se guarda y se ve al recargar.
  - «Contacto y redes» solo para quien publica.
  - El interruptor apagado oculta el contacto del perfil público, y encendido lo muestra sin ningún correo.
  - El perfil artístico y el musical no repiten el contacto.
  - Publicar un tema.
  - Resultado: 24 de 24.
- **`herramientas/`:** los guiones de Playwright y el de datos para repetir el recorrido.
  - `correr2.sh` hace el recorrido completo y `correr3.sh` solo las comprobaciones de campos.
  - Usan el `comun.sh` de la medición, que levanta la base limpia con `seed_demo`.

Las capturas están reducidas a 800 px de ancho, en JPEG, para que la carpeta pese poco. La tabla completa está en
`docs/auditoria/v0035.md` del repositorio.
