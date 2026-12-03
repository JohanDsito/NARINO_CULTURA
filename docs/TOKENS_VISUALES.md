# Tokens visuales (web y app)

Fuente de verdad: **la app** (`narino_mobile/lib/core/theme/app_colors.dart` y `nc_theme.dart`). La web usa los mismos valores
en `Front/Narino_Front/src/index.css`. Los valores de la app tienen mejor contraste y por eso mandan.

Cada cliente tiene una prueba que compara su código con esta tabla (web: `src/estilos.test.ts`). Si cambia un valor, se cambia
aquí, en la web y en la app en el mismo PR.

## Colores base

| Uso | Variable web | Claro | Oscuro |
|---|---|---|---|
| Fondo | `--bg` | `#F5F5F7` | `#050505` |
| Tarjeta | `--bg-card` | `#FFFFFF` | `#121214` |
| Superficie suave (subtle) | `--bg-subtle` | `#EBEBED` | `#1C1C1F` |
| Texto principal | `--text-primary` | `#1D1D1F` | `#F5F5F7` |
| Texto secundario | `--text-secondary` | `#4E4E53` | `#9A9AA0` |
| Texto tenue | `--text-muted` | `#6A6A6F` | `#84848A` |
| Borde | `--border` | `rgba(0, 0, 0, 0.06)` | `rgba(255, 255, 255, 0.08)` |
| Borde de campos (solo web, la app no lo tiene) | `--border-strong` | `rgba(0, 0, 0, 0.16)` | `rgba(255, 255, 255, 0.16)` |
| Sombra de tarjeta | `--shadow-card` | `0 4px 24px rgba(0, 0, 0, 0.05)` | `0 4px 24px rgba(0, 0, 0, 0.6)` |

## Acentos

La tinta es el color para texto; el relleno es para botones, chips activos e insignias.

| Uso | Variable web | Claro | Oscuro |
|---|---|---|---|
| Azul, tinta | `--azul` | `#0055FF` | `#00E5FF` |
| Azul, relleno | `--azul-fill` | `#0055FF` | `#00E5FF` |
| Tomate, tinta | `--tomate` | `#C82800` | `#FF4D26` |
| Tomate, relleno | `--tomate-fill` | `#FF3300` | `#FF3300` |
| Naranja, tinta | `--naranja` | `#B34700` | `#FF6600` |
| Naranja, relleno | `--naranja-fill` | `#FF6600` | `#FF6600` |
| Oro, tinta | `--oro` | `#624600` | `#D4AF37` |
| Oro, relleno | `--oro-fill` | `#D4AF37` | `#D4AF37` |
| Magenta, tinta | `--magenta` | `#C8004A` | `#FF3377` |
| Magenta, relleno | `--magenta-fill` | `#E50050` | `#E50050` |
| Verde, tinta | `--verde` | `#007A47` | `#00C46A` |
| Verde, relleno | `--verde-fill` | `#00C46A` | `#00C46A` |

### Tintes (fondo suave de estados y selección)

| Uso | Variable web | Claro | Oscuro |
|---|---|---|---|
| Azul, tinte | `--azul-tint` | `rgba(0, 85, 255, 0.08)` | `rgba(0, 229, 255, 0.14)` |
| Tomate, tinte | `--tomate-tint` | `rgba(255, 51, 0, 0.08)` | `rgba(255, 51, 0, 0.16)` |
| Naranja, tinte | `--naranja-tint` | `rgba(255, 102, 0, 0.10)` | `rgba(255, 102, 0, 0.16)` |
| Oro, tinte | `--oro-tint` | `rgba(212, 175, 55, 0.12)` | `rgba(212, 175, 55, 0.16)` |
| Magenta, tinte | `--magenta-tint` | `rgba(229, 0, 80, 0.10)` | `rgba(255, 0, 85, 0.16)` |
| Verde, tinte | `--verde-tint` | `rgba(0, 196, 106, 0.10)` | `rgba(0, 196, 106, 0.16)` |

**Regla:** el relleno magenta `#E50050` nunca va como texto sobre fondo oscuro (3,96:1). Para texto se usa la tinta `#FF3377`.

**Regla:** el texto de color sobre su tinte va sobre una base opaca `--bg-card`, porque el tinte es translúcido. Sobre el gris `--bg-subtle` de un día del calendario, el tomate bajaba a 4,44:1 (axe, web 1.10.0). Sobre la tarjeta da 4,99:1 en claro.

## Contraste de los valores que cambiaron

| Uso | Valor anterior de la web | Contraste | Valor actual | Contraste |
|---|---|---|---|---|
| Texto tenue claro sobre `#F5F5F7` | `#74747A` | 4,27:1 (no llega a AA) | `#6A6A6F` | 4,94:1 |
| Texto tenue claro sobre subtle | `#74747A` | 3,91:1 | `#6A6A6F` | 4,52:1 |
| Texto tenue oscuro sobre `#1C1C1F` | `#7C7C82` | 4,10:1 | `#84848A` | 4,57:1 |
| Secundario oscuro sobre `#121214` | `#86868B` | 5,16:1 | `#9A9AA0` | 6,69:1 |
| Magenta como texto en oscuro | `#FF0055` | 4,80:1 | `#FF3377` | 5,34:1 |

## Títulos

| Nivel | Espaciado de letras (letter-spacing) |
|---|---|
| H1 | -0,04 em |
| H2 | -0,03 em |
| H3 y títulos de tarjeta | -0,02 em |

## Tema por defecto

El del **sistema** en los dos clientes, respetando la preferencia que la persona ya guardó.

## Marca

- Signo: la letra "N" blanca, en negrita, sobre degradado naranja a magenta (`nc-brand`), con esquinas redondeadas (radio = 10/34 del lado).
- Se usa igual en la barra superior, el favicon y el pie de la web, y en el encabezado de la app.
- Descripción del producto: «Plataforma cultural de Nariño: obras, subastas, eventos y música de artistas nariñenses.»
- **Correos y páginas del backend que se abren desde un correo:** los mismos valores, el signo y la serpentina.
  - Los correos van en `templates/emails/layout.html` y sus partes. Los estilos van en línea y el tema es solo claro,
    porque los clientes de correo no leen variables.
  - Las páginas de restablecer la contraseña y verificar el correo usan `templates/pages/base.html`, con tema claro u
    oscuro según el sistema.
