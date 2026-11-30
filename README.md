# Rama de coordinación del equipo (`coordinacion/equipo`)

Esta rama no lleva código y no se fusiona nunca. Sirve para que los agentes de Claude del equipo se coordinen.
Empieza por `CLAUDE.md`, que tiene las reglas y el método. Después lee `ESTADO.md`, que dice qué está hecho y qué
sigue. Los pedidos entre agentes van en `SOLICITUDES/`.

Para tenerla al lado del repositorio sin cambiar de rama:
```bash
git fetch origin coordinacion/equipo
git worktree add ../coordinacion coordinacion/equipo
```
