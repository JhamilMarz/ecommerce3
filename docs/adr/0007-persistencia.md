# 0007. PostgreSQL, schema por módulo y scripts SQL versionados

- **Estado:** Propuesto
- **Fecha:** 2026-12-09

## Contexto

Se usa PostgreSQL. Cada módulo debe poder moverse a su propia base de datos sin reescritura.

## Decisión

- Un servidor PostgreSQL, una base `ecommerce`, **un schema por módulo** (`products`, `platform`, ...). Keycloak usa otra base en el mismo servidor.
- Cada módulo tiene su propio `DbContext` (EF Core + Npgsql) limitado a su schema y su propio usuario de base de datos con permisos solo sobre ese schema (a decidir en la spec si se aplica desde fase 1).
- Prohibido: foreign keys, joins o vistas entre schemas de módulos distintos. Las referencias a otro módulo son ids sin FK.
- Esquema mediante **scripts SQL versionados**, no migraciones de EF:
  - Ubicación: `modules/<Modulo>/db/NNN__descripcion.sql`, numeración por módulo. El módulo se lleva sus scripts al copiarse o separarse (ADR 0016).
  - Ejecutor: **DbUp** (open source, estándar en .NET) o equivalente, registrado en tabla de journal por schema.
  - Desarrollo: se aplican al arrancar. Producción: job o contenedor de migración antes del despliegue.
- Convenciones: snake_case, ids `uuid` v7 generados en la aplicación, `created_at` / `updated_at` `timestamptz`, concurrencia optimista con `xmin`.
- Acceso a datos: EF Core por defecto. Dapper permitido para consultas de lectura pesadas.

## Alternativas consideradas

- **Migraciones EF Core.** Cómodas, pero el SQL generado es menos revisable y acopla el esquema al modelo. Rechazado para producción.
- **Flyway / Liquibase.** Estándares maduros (comunes en banca), requieren JVM o binario extra. Válidos si se prefiere herramienta fuera de .NET.
- **Base de datos por módulo desde el inicio.** Más infraestructura sin beneficio hoy.

## Consecuencias

- Positivo: separar un módulo = apuntar su connection string a otra base y ejecutar sus scripts.
- Negativo: escribir SQL a mano. Mitigación: revisión en PR y `MODULE.md` del módulo actualizado (ADR 0017).

## Camino de escalamiento

PgBouncer para pooling, réplicas de lectura (connection string de lectura en el módulo), base por servicio.
