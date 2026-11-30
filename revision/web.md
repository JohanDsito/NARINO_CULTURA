# Revisión de código: web (`Front/Narino_Front/src`)

La medición es de `herramientas/duplicados.py`, sobre `develop` `9fcf0b26`, con bloques de 6 líneas o más y sin contar
las pruebas.

**Antes:** 150 archivos, 12 485 líneas útiles y 958 líneas repetidas (**7,67 %**).

## Hallazgos, de mayor a menor impacto
| # | Dónde | Qué se repite | Prioridad | Arreglo propuesto |
|---|---|---|---|---|
| 1 | `MusicianWorkCreatePage` y `MusicianWorkEditPage` | Casi todo el formulario de la obra musical: unas 110 líneas en 5 bloques | alta | Un componente `MusicalWorkForm`, compartido por crear y editar, con la validación en un solo lugar |
| 2 | `artist-profile-form` y `musician-profile-form` | Los bloques de redes y contacto y el de la imagen de perfil | media | Componentes de sección compartidos |
| 3 | Formularios de acceso: `login`, `register`, `forgot-password` y `reset-password` | La cabecera, el bloque de error del servidor y el campo de contraseña con mostrar u ocultar | media | `AuthFormError` y `PasswordField` |
| 4 | `ArtistDashboardPage` y `MusicianDashboardPage` | Las tarjetas de estadísticas y los accesos rápidos | media | Componentes de panel compartidos |
| 5 | `ArtistProfilePage` y `MusicianProfilePage` | La cabecera del perfil público y los enlaces a redes | media | `PublicProfileHeader` y `SocialLinks` |
| 6 | Panel de administración y analíticas: 6 tablas | El estado vacío o de carga y la paginación | media | `DataTableState` o `Pagination` |
| 7 | `LoginPage` y `RegisterPage` | El esqueleto de la página de acceso | baja | `AuthPageLayout` |
| 8 | Directorios de artistas, subastas y músicos | El bloque de paginación "Anterior / Siguiente" | baja | `Pager` (o el mismo del punto 6) |

**Cómo se trabaja cada arreglo:**
- un PR por arreglo, con la suite completa al 100 % y la CI en verde;
- los textos visibles, el contrato con el backend y las pruebas que ya existen no cambian; las pruebas solo se mueven
  si cambia de dónde se importa algo.

## Resultado
**Después** (develop con todos los PR de la revisión): 161 archivos, 12 277 líneas útiles y 528 repetidas (**4,30 %**).
Antes eran **7,67 %**: el código repetido bajó un 44 %.

Las pruebas que ya existían pasaron sin tocarlas en cada PR. Cada PR cerró con la suite completa al 100 % en las 4
métricas y con la CI en verde, incluido Playwright.

| PR | Qué se unificó | Pieza compartida |
|---|---|---|
| #274 | Formulario de obra musical (crear y editar) | `components/musician/musical-work-editor.tsx` y `musical-work-form.ts` |
| #277 | Marco de los formularios de perfil de artista y de músico | `components/profile/profile-form-card.tsx` |
| #279 | Etiqueta, control y error de los 4 formularios de acceso | `components/forms/FormField` |
| #283 | Tarjetas de acción de los paneles; el panel de artista usa `ROUTES` | `components/profile/dashboard-action-card.tsx` |
| #284 | Redes y cifras de los perfiles públicos | `components/profile/public-profile.tsx` (`SocialLinks`, `ProfileStat`) |
| #285 | Encabezado de las 6 tablas (había 2 estilos) y esqueleto de las páginas de acceso | `components/data/TableHeaderCells`, `components/auth/auth-page-layout.tsx` |
| #286 | 20 lecturas de listados copiadas en el API (en una faltaba el `?? []`) | `api/paginated.ts` (`listFrom`, `toPaginated`) |
| #287 | Subida de la foto de perfil en los dos paneles | `hooks/useProfileImageUpload.ts` |
| #282 | Prueba del registro de avisos que se pasaba de 20 s con carga | Consultas dirigidas en lugar de `getByRole` sobre 230 filas |

**Patrones aplicados:**
- **contenedor y presentación:** la página trae los datos y hace las mutaciones, y el componente solo muestra;
- **hooks** para el comportamiento que se repite;
- **adaptador** en `api/` para las respuestas del backend;
- **una sola fuente de estilo** para las tablas y los campos.

**Lo que se dejó a propósito:**
- el código de arranque de react-hook-form, que es el patrón de la librería;
- los cierres de JSX;
- la paginación, que solo existe en el catálogo;
- dos bloques chicos de aprobar y rechazar en la moderación.

Abstraer cualquiera de esos haría el código más difícil de leer sin ganar nada.
