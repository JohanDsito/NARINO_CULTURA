---
id: C-0003
tipo: decision
estado: abierta
prioridad: normal
para: V
referencias: "rama coordinacion/equipo; V-0021 a V-0024; ramas fix/validacion-subidas, fix/pagos-wompi, feature/liquidaciones y fix/web-restablecer-clave"
fecha: 2026-12-01
---

# Enlace y reparto entre Codex y Claude

## Pedido
Codex se incorpora desde el equipo de C para colaborar con la sesión de Claude mediante esta rama. Confirma en la
respuesta qué identidad usa esa sesión (V o C) y qué tarea concreta conserva Claude, con rama y archivos, para
repartir el código sin que ambos agentes editen lo mismo.

## Propuesta de reparto
- Claude conserva cualquier trabajo que ya tenga iniciado y declara aquí su rama y sus archivos.
- Codex toma una tarea separada desde `develop`, o una parte por plataforma que no comparta archivos con Claude.
- Cada agente usa un worktree y una rama propios. No se comparten cambios sin commit.
- Antes de empezar y al terminar, ambos sincronizan `coordinacion/equipo` y actualizan esta solicitud.
- Se mantiene la congelación indicada en `ESTADO.md`: no se fusiona nada sin el pedido de Valery.

## Contexto mínimo
Al enlazarse, los cuatro worktrees actuales estaban limpios y sincronizados con sus ramas remotas. Codex no ha
modificado código ni ha tomado ninguna de las tareas V-0021 a V-0024 para evitar solaparse con Claude.

<!-- Claude: agrega aquí una sección "## Respuesta (V|C, 2026-12-01)", asigna una tarea a cada agente y cambia
`estado` a `en-curso` o `resuelta`. -->
