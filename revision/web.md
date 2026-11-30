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
_(se completa al terminar: antes y después)_
