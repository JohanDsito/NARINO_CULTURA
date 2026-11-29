# Glosario de estados

Una sola etiqueta por valor del backend, la misma en la web y en la app. Cada cliente tiene una prueba que compara su código con
estas tablas (web: `Front/Narino_Front/src/constants/glosario.test.ts`).

El **plural** es el que se usa en las pestañas y los filtros.

| Objeto | Valor | Etiqueta | Plural |
|---|---|---|---|
| Obra | DISPONIBLE | Disponible | Disponibles |
| Obra | EN_SUBASTA | En subasta | En subasta |
| Obra | VENDIDA | Vendida | Vendidas |
| Obra | INACTIVA | Inactiva | Inactivas |
| Subasta | PENDIENTE | En revisión | En revisión |
| Subasta | ACTIVA | En curso | En curso |
| Subasta | CERRADA | Finalizada | Finalizadas |
| Subasta | CANCELADA | Cancelada | Canceladas |
| Pedido | PENDIENTE | Pendiente | Pendientes |
| Pedido | PAGADO | Pagado | Pagados |
| Pedido | CANCELADO | Cancelado | Cancelados |
| Pedido | REEMBOLSADO | Reembolsado | Reembolsados |
| Rol | ARTISTA | Artista | — |
| Rol | COMPRADOR | Comprador | — |
| Rol | GESTOR_CULTURAL | Gestor cultural | — |
| Rol | ADMINISTRADOR | Administrador | — |

## Notas

- El backend no tiene estado de obra PENDIENTE. Las obras que espera la moderación del administrador están INACTIVAS.
- La pastilla «EN VIVO» de la app es decorativa y se conserva.
