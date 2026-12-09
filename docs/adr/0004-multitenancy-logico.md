# 0004. Multitenancy con aislamiento lógico

- **Estado:** Aceptado
- **Fecha:** 2026-12-09

## Contexto

Varios tenants comparten la aplicación. Se prioriza eficiencia e infraestructura mínima.

## Decisión

- Una base de datos compartida. Cada tabla de negocio tiene `tenant_id uuid not null` (id de la Organization de Keycloak).
- El tenant sale **siempre** del token (`ITenantContext`). Nunca del body, query ni route. Excepción: endpoints de administración de plataforma, con permiso explícito y chequeo `TenantAccess.Check`.
- `Platform.Data` aplica un **global query filter** de EF Core por `tenant_id` y rellena `tenant_id` al insertar.
- Índices compuestos empiezan por `tenant_id`.
- Segunda barrera opcional: **Row-Level Security** de PostgreSQL con `SET app.tenant_id` por conexión. Se decide en la spec de tenants (recomendado activarla en tablas sensibles).
- Los tests de integración incluyen una matriz "usuario del tenant A no ve datos del tenant B" por endpoint.

## Alternativas consideradas

- **Schema por tenant.** Migraciones N veces, más conexiones. Rechazado por ahora.
- **Base de datos por tenant.** Aislamiento físico, costo alto. Solo si un cliente lo exige por contrato.

## Consecuencias

- Positivo: un solo pool de conexiones, una migración, costo mínimo.
- Negativo: un bug en el filtro filtra datos entre tenants. Mitigación: filtro central, RLS opcional, matriz de tests.
- `ITenantContext` permite cambiar a schema o base por tenant más adelante sin tocar módulos.

## Camino de escalamiento

Particionamiento de tablas grandes por `tenant_id` (PostgreSQL declarative partitioning) o mover tenants grandes a una base dedicada (resolución de connection string por tenant).
