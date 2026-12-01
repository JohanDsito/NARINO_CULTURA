# MO-SEG-03 — validación del certificado del servidor — 2026-11-30, ELI-NX9 (Android 17, API 37)

No se instaló ninguna herramienta externa: en lugar de mitmproxy se usó un servidor HTTPS local con un certificado
**autofirmado** (`CN=127.0.0.1`, ver `certificado_autofirmado.txt`), alcanzable desde el teléfono con
`adb reverse tcp:8443 tcp:8443`, y la app compilada con `--dart-define=API_BASE_URL=https://127.0.0.1:8443`.
Si la app validara mal, el saludo TLS terminaría y el servidor recibiría la petición de login.

| Comprobación | Resultado |
|---|---|
| Login por la API (`ApiClient`, el mismo Dio de la app) | `HandshakeException: CERTIFICATE_VERIFY_FAILED: self signed certificate`, sin respuesta |
| Login por la pantalla | No entra; muestra un aviso de error y no guarda tokens |
| Lo que recibió el servidor | 0 peticiones HTTP; 2 saludos TLS cortados por el cliente (`servidor.log`) |

**Resultado: PASA.** Observación de UX (no de seguridad): ante este error la pantalla dice «Ocurrió un error
inesperado. Intenta de nuevo.»; sería más claro decir que la conexión no es segura.
Archivos: `mo_seg_03_tls_test.dart`, `servidor_tls.py`, `salida_prueba.txt`, `servidor.log`.
