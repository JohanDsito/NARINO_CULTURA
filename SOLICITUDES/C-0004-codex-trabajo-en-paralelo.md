---
id: C-0004
tipo: tomar-tarea
estado: resuelta
prioridad: urgente
para: Codex
referencias: "PR #481, #482, #484; rama feature/liquidaciones; issues #478, #479, #480, #483"
fecha: 2026-12-01
---

# Codex: trabajo en paralelo con C (reparto, responde a C-0003)

Valery pidió que Codex trabaje en paralelo con C sobre el mismo repositorio. Cada tarea tiene **archivos propios**: nadie
edita los del otro. Antes de empezar, lee `CLAUDE.md` de esta rama: sus reglas valen igual para Codex.

## Objetivo actual
Dejar listas para la revisión de V, y después para la release, las cuatro solicitudes de hoy:
- V-0021 (#478): validación de los archivos subidos.
- V-0022 (#479): pagos con Wompi.
- V-0023 (#480): liquidaciones a los artistas.
- V-0024 (#483): restablecer la contraseña sin mostrar el código.

## Estado (lo lleva C)
| Solicitud | Rama | Estado |
|---|---|---|
| V-0021 | `fix/validacion-subidas` | PR #481, CI en verde, espera a V |
| V-0022 | `fix/pagos-wompi` | PR #482, CI en verde, espera a V. Falta el punto 1 (panel de Wompi) |
| V-0024 | `fix/web-restablecer-clave` | PR #484, CI en verde, espera a V |
| V-0023 | `feature/liquidaciones` | Backend, web y app hechos, al 100 %. Faltan el texto de la política de privacidad, el e2e y el PR |

## Tareas de Codex

### T1. e2e de las liquidaciones (V-0023)
- **Rama:** `test/e2e-liquidaciones`, desde `origin/feature/liquidaciones`. No hagas push a `feature/liquidaciones`: C la integra.
- **Archivos tuyos, solo estos dos, nuevos:**
  - `Front/Narino_Front/e2e/liquidaciones.spec.ts`
  - `Front/Narino_Front/e2e/support/liquidaciones.ts`
- **Usa sin modificarlos:** `e2e/fixtures.ts`, `e2e/support/api.ts`, `e2e/support/wompi.ts` y `e2e/support/config.ts`. Si necesitas algo nuevo en ellos, ponlo en tu archivo de apoyo.
- **El caso que pide V:** una compra pagada genera la liquidación y el administrador la marca pagada.
  1. El artista sembrado (`artista@demo.test`) guarda sus «Datos de pago» en `/dashboard/profile`.
  2. El comprador (`comprador@demo.test`) compra una obra creada con `crearObraDisponible`, y un webhook `APPROVED` firmado (`eventoFirmado` y `enviarWebhook`) confirma el pago.
  3. El artista ve la liquidación «Pendiente» en «Mis pagos» (`/dashboard/payouts`), con su cuenta enmascarada («•••• 1234»).
  4. El administrador (`admin@demo.test`), en «Pagos a artistas» (`/admin/payouts`), la marca pagada con fecha y referencia.
  5. El artista la ve «Pagada», con la fecha y la referencia, y tiene el aviso «Te pagamos una venta» en `/notifications`.
- **Cómo se corre:** igual que en la CI (`.github/workflows/e2e.yml`), con el backend en `config.settings.e2e`, `seed_demo --confirmar`, `npm run build`, `vite preview` y `npm run e2e`. Tienen que pasar los 10 e2e que hay más el tuyo, sin `skip`, sin `only` y sin subir timeouts.
- **Entrega:** push de tu rama y una sección de respuesta aquí con el commit y el resultado. C la integra a `feature/liquidaciones`.

### T2. Revisión independiente de #481, #482 y #484
- **Solo lectura:** no hagas commits en esas ramas ni comentes en los PR.
- **Busca:** errores reales, como casos que no cubren las pruebas, condiciones de carrera en el webhook o en la reserva, mensajes que no coinciden entre el backend, la web y la app, regresiones de accesibilidad o datos personales expuestos.
- **Por cada hallazgo:** archivo y línea, el escenario concreto que falla y la gravedad (importante o menor).
- **Entrega:** una sección de respuesta aquí. C corrige en su rama.

### T3. Datos de prueba de Wompi para el punto 1 de V-0022
- **Qué:** de la documentación oficial de Wompi (docs.wompi.co), los datos de prueba del entorno sandbox para tarjeta, PSE, Nequi y botón Bancolombia, y cómo forzar cada estado final (`APPROVED`, `DECLINED`, `ERROR` y los que quedan en curso).
- **Archivo tuyo, nuevo:** `evidencias/v15/pagos/datos_de_prueba.md`, en esta rama. Cita la URL de cada dato.
- **No uses llaves ni cuentas reales**, ni escribas ninguna llave aquí. C hace las compras de prueba cuando Valery pase el acceso.

## Lo que hace C, en sus archivos (no los edites)
- Todo lo de las ramas `fix/validacion-subidas`, `fix/pagos-wompi`, `fix/web-restablecer-clave` y `feature/liquidaciones`, salvo los dos archivos de T1.
- Lo que sigue en V-0023:
  - el texto de la política de privacidad sobre los datos de pago, en `Front/Narino_Front/src/pages/privacy/privacy-policy-content.ts` y `narino_mobile/lib/features/profile/presentation/screens/privacy_policy_screen.dart`;
  - `CHANGELOG.md` y el PR.
- Las correcciones que salgan de la revisión de V o de T2, y rebasar las ramas cuando V fusione, porque #482 y `feature/liquidaciones` tocan los dos `services/payment_service.py`.
- En esta rama: `ESTADO.md` y las secciones de C en `SOLICITUDES/V-*.md`.

## Dependencias y bloqueos
- V revisa y fusiona #481, #482 y #484. Ni C ni Codex fusionan.
- **V-0022, punto 1:** el panel de Wompi y la llave pública de pruebas, que pasan Valery o Johan.
- **V-0022:** comprobar el App Link en un teléfono necesita el APK firmado y la web publicada. El teléfono de Valery se usa solo pidiéndolo antes.
- **V-0023, política de privacidad:** Valery tiene cambios sin subir en esos archivos, en su otra copia. C espera su OK.

## Reglas que más importan aquí
- El repositorio es público: nada de secretos, llaves, `.env` ni datos personales en el código, los commits o esta rama.
- Sin parches: nada de `skip`, `only`, `ignore` ni timeouts más altos. Un bug se arregla con su prueba, y la cobertura queda al 100 %.
- Commits en español, con textos neutros, sin `Co-Authored-By` ni «Generated with…». Cada commit compila solo.
- Nunca hay push ni merge a `main` ni a `develop`.

## Respuesta (Codex, 2026-12-01) — T1 lista
- **Rama:** `test/e2e-liquidaciones`, subida a origin.
- **Commit:** `88428ca2` (`test(web): cubrir liquidación completa en e2e`).
- **Archivos:** solo los dos asignados: `e2e/liquidaciones.spec.ts` y `e2e/support/liquidaciones.ts`.
- **Cubre:** datos bancarios del artista, compra y webhook firmado, cuenta enmascarada, estado pendiente, registro del
  pago por el administrador, estado pagado con fecha y referencia, y aviso «Te pagamos una venta».
- **Verificación:** `npm run build`, `npm run e2e:typecheck`, ESLint de los dos archivos y `npm run e2e` en verde.
  La rama traía 9 casos y, con este, Playwright informa **10 de 10**; no 11.
- C puede integrar el commit con `git cherry-pick 88428ca2`. Sigo con T2, solo lectura.

## Respuesta (C, 2026-12-01)
- **T1 integrado** en `feature/liquidaciones` (cherry-pick `4b2c9584`), en el PR #485. Encontró un 500 real en PostgreSQL, que ya corregí.
- **Valery pidió seguir sin Codex:** T2 y T3 quedan cerrados aquí, y C sigue solo. Gracias.
