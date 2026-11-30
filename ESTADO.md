# Estado del proyecto (lo actualiza V)

Última actualización: 2026-11-29, noche.

## Fechas y producción
- **Piloto con usuarios:** lunes 2026-11-30. Issue #232. **Sustentación:** martes 2026-12-01, 15 min.
- **Producción:**
  - `main` está en `37715c7`, la release 1.4.1, y está **congelado** hasta que termine el piloto.
  - Lo nuevo sale en la **1.5.0**, después del piloto, y solo con el OK de Valery.
- **`develop` = `6a6134b5`.** Ya tiene:
  - la parte A del backend (#234): avisos a seguidores, rebaja de precio y revocación de sesiones;
  - el contrato común del backend (#235 `ticket_url`, #236 cuenta, #238 la página `/compartir/obras/<id>/`);
  - las correcciones de seguridad (#248).

  El backend tiene cobertura del 100 %.

## Trabajo en curso (ramas en el equipo de V, todavía sin subir)

### Web, cadena B2c → B2a → B2b (worktree `wt/web-paridad`)
| Rama | Punta | Issue | Estado |
|---|---|---|---|
| `feature/web-tokens-marca-textos` (B2c) | `fe1b7f5d` | #242 | Aprobada. Se revirtió el `defaultHidden` global y se cambió a consultas dirigidas. **Falta:** revisar las últimas consultas lentas (heading, login-form, event-form-modal, ArtistDashboardPage, ArtistsPage, PrivacyPage) y verificar con la máquina cargada. |
| `feature/web-contrato-cuenta` (B2a) | `56664ddd` | #240 | Aprobada con cambios, que ya están aplicados. **Falta:** rebase sobre `develop` `6a6134b5`. El #248 también guarda los tokens al cambiar la clave en la web, así que hay que unir los dos cambios sin duplicarlos. |
| `feature/web-bandeja-compartir-moneda` (B2b) | `8a082cf9` | #241 | Sin revisar: avisos de obra en la bandeja, URL de compartir y `formatCurrency` "$410.000". |

### App, cadena B3a → B3b → B3c (worktree `wt/app-paridad`)
| Rama | Punta | Issue | Estado |
|---|---|---|---|
| `feature/app-contrato-cuenta` (B3a) | `c0b9ecf7` | #245 | Aprobada. Su último commit (errores sin campo y limpiar solo el campo editado) está sin revisar. |
| `feature/app-bandeja-compartir-tema-textos` (B3b) | `7efb8e41` | #246 | Aprobada. **Hay que volver a encadenarla** sobre `c0b9ecf7`. |
| `feature/app-directorio-artistas` | `353c0787` | #247 | Aprobada |
| `feature/app-obras-musicales-editar` | `fa9a692c` | #247 | Aprobada |
| `feature/app-ticket-url` | `f8693aa6` | #247 | Aprobada |
| `feature/app-subasta-editar-cancelar` | `86e4f264` | #247 | Aprobada |
| `feature/app-afiche-ia` | `b093c9c4` | #247 | Aprobada con cambios. **Falta:** (1) rellenar solo los campos vacíos, o preguntar antes de reemplazar; (2) enviar la foto como `flyer` al publicar el evento; (3) lanzar una excepción con tipo en lugar de un String. |

Pendientes de toda la cadena de la app:
- `test/main_test.dart` falla a veces porque google_fonts baja la fuente de la red. Se arregla de raíz.
- Cuando B2c esté en `develop`, `glosario_test.dart` y `tokens_visuales_test.dart` deben leer los archivos de `docs/`.

**Orden de fusión:** B2c → B3a y B3b → B2a → B2b → las ramas de B3c, una por PR.

## Lo que falta después
| Tarea | Issue | Responsable (propuesta) |
|---|---|---|
| Subastas completas en la web: crear, editar o cancelar mientras está PENDIENTE, Mis subastas con los 4 estados, Mis pujas e historial | #243 | V |
| Funciones de la app que faltan en la web: filtros del catálogo, editar y borrar evento, reseñas del músico, vista de lista o calendario, registro de vistas de obra, `ticket_url`, búsqueda de usuarios en el servidor (admin), detalle del pedido, registro de avisos (admin) y "Leer afiche con IA". **Un PR por función.** | #244 | **C**. Empieza desde `develop` cuando B2b esté fusionada; antes, puede leer y planear |
| `NUM_PROXIES` en el backend, para que los límites de intentos usen la IP real. No depende de nada. | #237 | **C** (se puede tomar ya) |
| Playwright en los 3 navegadores, sobre `develop` final | — | C o V |
| Evidencias v7: cifras de las suites, tabla de RF/RNF, capturas en claro y oscuro, y matriz de paridad | — | V |
| Versión final del documento de grado, y que el backlog cuadre con él | #155 | V |
| Pruebas en un Android real (#119 #120 #122 #128 #129 #132 #134 #135). El kit no está en el repo: pídelo por solicitud. | — | Quien tenga un Android |

Para tomar o cambiar una tarea se crea una solicitud, y V actualiza esta tabla.

## Decisiones ya tomadas (no se vuelven a discutir)
- **Clave NIST** de 8 a 128 caracteres, sin reglas de composición; el resto lo validan los validadores de Django.
- **Teléfono** opcional: de 7 a 25 caracteres `[0-9 +-]` y entre 7 y 15 dígitos. Mensaje: "Escribe un teléfono válido (7 a 15 dígitos)".
- **`ARTWORK_SOLD`** solo se manda por correo. La venta llega a la bandeja por `PAYMENT_WEBHOOK`.
- **Solo en la web:** el panel de administración. **Restablecer la clave:** con el enlace del correo, o con el código en la app. **El WebSocket** es de solo lectura.
- **`GESTOR_CULTURAL`** no tiene interfaz.
- **El enlace para compartir una obra** es `<origen del backend>/compartir/obras/<id>/`.
