# 0013. Módulo de prueba "Productos" (walking skeleton)

- **Estado:** Aceptado
- **Fecha:** 2026-12-09

## Contexto

Antes de un módulo real, se quiere validar la arquitectura de punta a punta con un módulo mínimo.

## Decisión

Módulo `Products` con una sola tabla, usado para ejercitar cada ADR:

| Pieza de arquitectura | Cómo la ejercita Products |
|-----------------------|---------------------------|
| Módulos (0001) | `Products.Contracts`, `Products.Core`, `Products.Api` |
| Plataforma y modos (0002) | Corre en Standalone sin Keycloak y en Integrated con Keycloak |
| Keycloak (0003) | Login real, roles en token |
| Tenants (0004) | Filtro por `tenant_id`, test cruzado A/B |
| Permisos (0005) | `products.product.read/create/update/delete`, roles `products-viewer`, `products-admin` |
| Menú (0006) | Entrada "Productos" en `/api/platform/me` |
| Persistencia (0007) | Schema `products`, script `modules/Products/db/001__create_product.sql` |
| Eventos (0008) | `ProductCreated` vía outbox, consumidor de ejemplo que registra un log |
| Caché (0009) | `GET /products/{id}` con HybridCache e invalidación al actualizar |
| Errores (0010) | `Products.NotFound`, `Products.SkuDuplicated`, validaciones |
| Observabilidad (0011) | Traza de punta a punta con `tenantId` |
| Despliegue (0012) | `docker compose up` |
| Portabilidad (0016) | Se desarrolla y prueba solo, y se integra copiando `modules/Products/` |
| Tests (0018) | Unit, integración con Testcontainers, matriz de tenants, arquitectura |
| CI (0019) | Pipeline completo en PR |

Tabla propuesta `products.product`:

| Columna | Tipo |
|---------|------|
| id | uuid (v7) PK |
| tenant_id | según ADR 0004 |
| sku | varchar(64), único por tenant |
| name | varchar(200) |
| price | numeric(18,2) |
| is_active | boolean |
| created_at, updated_at | timestamptz |

Endpoints: `GET /api/v1/products` (paginado), `GET /api/v1/products/{id}`, `POST`, `PUT /{id}`, `DELETE /{id}`.

## Consecuencias

- El módulo es desechable. Se puede borrar cuando exista el primer módulo real.
- Toda decisión que el walking skeleton invalide se corrige en el ADR correspondiente antes del primer módulo real.
