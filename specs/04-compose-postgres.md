# SPEC 04 — Docker Compose con PostgreSQL

> **Status:** Borrador
> **Depends on:** ninguno
> **Part of:** Esqueleto (SPEC 01–05)
> **Date:** 2026-12-10
> **Objective:** Crear `docker-compose.yml` con el servicio `postgres` (bases `ecommerce` y `keycloak`), su init SQL y `.env.example`.
> **ADR:** 0012
> **Context:** ninguno

## Por qué

El desarrollo en modo Standalone solo necesita PostgreSQL (ADR 0012). Esta spec no depende del código .NET y puede implementarse en paralelo con las demás. Decisiones comunes del esqueleto: ver SPEC 01.

## Alcance

**Dentro:**

- `docker-compose.yml` con el servicio `postgres` (sin perfil: siempre se levanta).
- `docker/postgres/init/01__create_databases.sql`.
- `.env.example` y ajuste de `.gitignore`.

**Fuera:**

- Servicios `api`, `keycloak`, `otel`, `redis`, `kafka`: se agregan con su perfil en los grupos 7, 10 y futuros.
- Esquemas de módulos: los aplica DbUp (grupo 3), no el init.
- Backups, hosting y producción (ADR 0025, grupo 16).
- Testcontainers: no usa este compose.

## Modelo de datos

Init de PostgreSQL (solo corre con volumen vacío):

| Rol | Contraseña (solo desarrollo) | Base | Dueño |
|-----|------------------------------|------|-------|
| `ecommerce` | `ecommerce_dev` | `ecommerce` | `ecommerce` |
| `keycloak` | `keycloak_dev` | `keycloak` | `keycloak` |

El superusuario del contenedor es `postgres`, con contraseña `${POSTGRES_PASSWORD:-postgres_dev}`.

`.env.example` (valores solo de desarrollo, sin secretos reales):

```
POSTGRES_PASSWORD=postgres_dev
POSTGRES_PORT=5432
ConnectionStrings__Ecommerce=Host=localhost;Port=5432;Database=ecommerce;Username=ecommerce;Password=ecommerce_dev
```

## Nombres nuevos

- Crea: `docker-compose.yml`, `docker/postgres/init/01__create_databases.sql`, `.env.example`, `ecommerce_dev`, `keycloak_dev`.

## Plan de implementación

1. **Init SQL.** Crear `docker/postgres/init/01__create_databases.sql` con `CREATE ROLE ecommerce LOGIN PASSWORD 'ecommerce_dev'`, `CREATE DATABASE ecommerce OWNER ecommerce`, `CREATE ROLE keycloak LOGIN PASSWORD 'keycloak_dev'`, `CREATE DATABASE keycloak OWNER keycloak`. Un comentario inicial indica que los valores son solo de desarrollo.
2. **Compose.** Crear `docker-compose.yml` en la raíz con el servicio `postgres`: imagen `postgres:17-alpine`; `POSTGRES_PASSWORD: ${POSTGRES_PASSWORD:-postgres_dev}`; puerto `127.0.0.1:${POSTGRES_PORT:-5432}:5432`; volumen nombrado `pgdata` en `/var/lib/postgresql/data`; bind mount `./docker/postgres/init:/docker-entrypoint-initdb.d:ro`; `restart: unless-stopped`; healthcheck `pg_isready -U postgres` (intervalo 5 s, timeout 3 s, 10 reintentos). Declarar el volumen `pgdata` al final.
3. **Entorno.** Crear `.env.example`. En `.gitignore`, justo después de `.env.*`, agregar `!.env.example`. Confirmar con `git check-ignore -v .env.example` que ya no se ignora y que `.env` sí.

## Criterios de aceptación

- [ ] [normal] `docker compose config -q` termina sin error — [cmd] `docker compose config -q`
- [ ] [alto] `docker compose up -d --wait` deja `postgres` en estado `healthy` — [cmd] `docker compose up -d --wait`
- [ ] [alto] Con el contenedor arriba, `psql` conecta como `ecommerce` a la base `ecommerce` (`docker compose exec -e PGPASSWORD=ecommerce_dev postgres psql -h localhost -U ecommerce -d ecommerce -c 'select 1'`) — [cmd] `docker compose exec -T -e PGPASSWORD=ecommerce_dev postgres psql -h localhost -U ecommerce -d ecommerce -c 'select 1'`
- [ ] [alto] Igual como `keycloak` a la base `keycloak` con `keycloak_dev` — [cmd] `docker compose exec -T -e PGPASSWORD=keycloak_dev postgres psql -h localhost -U keycloak -d keycloak -c 'select 1'`
- [ ] [alto] El rol `ecommerce` puede ejecutar `create schema probe` en su base — [cmd] `docker compose exec -T -e PGPASSWORD=ecommerce_dev postgres psql -h localhost -U ecommerce -d ecommerce -v ON_ERROR_STOP=1 -c 'create schema probe' -c 'drop schema probe'`
- [ ] [normal] `docker compose down -v` borra el volumen y un nuevo `up` recrea ambas bases — [cmd] `docker compose down -v && docker compose up -d --wait`
- [ ] [normal] `git check-ignore .env.example` no devuelve ruta; `git check-ignore .env` sí — [cmd] `! git check-ignore -q .env.example && git check-ignore -q .env`
- [ ] [normal] El volumen de datos es nombrado (`pgdata`), no bind mount — [manual: lectura del compose]
- [ ] [normal] Build y suite de tests sin cambios — [n/a: la spec no toca código .NET]
- [ ] [normal] `scripts/verify-rules.sh` no reporta FAIL — [manual: comando]

## Decisiones

- **Sí:** un solo `docker-compose.yml` con perfiles; `postgres` sin perfil — cerrada por ADR 0012.
- **Sí:** volumen nombrado `pgdata` e init de solo lectura — cerrada por ADR 0012.
- **Sí:** `.env.example` versionado y `.env` ignorado — cerrada por ADR 0012.
- **Sí:** `postgres:17-alpine`. Motivo: LTS estable con soporte de Testcontainers y CloudNativePG. Dependabot (SPEC 05) lo actualiza.
- **Sí:** init en `.sql` con contraseñas fijas de desarrollo, como describe ADR 0012. Motivo: SQL no lee variables de entorno; el repositorio es público pero estos valores son solo de desarrollo (ADR 0019). Producción provisiona sus propios roles (ADR 0025).
- **Sí:** puerto publicado solo en `127.0.0.1`. Motivo: no exponer la base a la red local.
- **No:** script `.sh` de init con contraseñas de `.env`. Motivo: se aparta del ADR 0012 y complica sin beneficio en desarrollo.
- **No:** crear la base `keycloak` solo cuando exista Keycloak. Motivo: ADR 0012 crea ambas bases desde el inicio.

## Riesgos

| Riesgo | Mitigación |
|--------|------------|
| Alguien usa estas contraseñas fuera de desarrollo | Comentario en el SQL y en `.env.example`; ADR 0025 define producción |
| El init no corre si `pgdata` ya existe | Documentado: `docker compose down -v` resetea |

## Qué no está en esta spec

- Servicios `api`, `keycloak`, `otel`, `redis`, `kafka`.
- Conexión desde .NET (grupo 3).
- Backups y hosting.
