# 0012. Docker, volúmenes y despliegue (Kubernetes a futuro)

- **Estado:** Propuesto
- **Fecha:** 2026-12-09

## Decisión

### Un solo `docker-compose.yml` con perfiles

| Servicio | Perfil | Cuándo |
|----------|--------|--------|
| `postgres` | (siempre) | Siempre. Bases `ecommerce` y `keycloak` |
| `api` | `app` | Probar la imagen real. En el día a día la API corre desde el IDE (`dotnet watch`) |
| `keycloak` | `idp` | Solo modo Integrated |
| `otel` (Aspire Dashboard) | `obs` | Cuando se quiere ver trazas |
| `redis`, `kafka` | `scale` | Futuro, apagados |

Comandos típicos:

```bash
docker compose up -d                       # solo postgres: modo Standalone
docker compose --profile idp up -d         # + keycloak
docker compose --profile app --profile idp up -d   # todo en contenedores
docker compose down -v                     # reset total (borra volúmenes)
```

### Volúmenes

- `pgdata`: **volumen nombrado** para datos de PostgreSQL. Nunca bind mount para datos (permisos y rendimiento).
- `docker/postgres/init/*.sql`: bind mount de solo lectura a `/docker-entrypoint-initdb.d`. Crea las bases `ecommerce` y `keycloak` y sus usuarios. Solo corre con volumen vacío.
- `docker/keycloak/realm-ecommerce.json`: bind mount de solo lectura, importado con `--import-realm` (realm como código: clients, roles, organización y usuarios de prueba).
- Los esquemas de los módulos no van en init: los aplica DbUp (ADR 0007), igual en dev, CI y producción.
- Tests: **sin volúmenes**. Testcontainers crea contenedores efímeros (ADR 0018).

### Configuración y secretos

- `.env.example` versionado; `.env` en `.gitignore`.
- La API lee todo de variables de entorno (`ConnectionStrings__Ecommerce`, `Platform__Mode`, `Auth__Authority`).
- Producción: secretos del orquestador (Kubernetes Secrets / gestor de secretos), nunca en la imagen.

### Imagen de la API

- `host/Dockerfile` multi-stage: `sdk` para build, `aspnet` chiseled (sin shell) para runtime, usuario no root, puerto 8080.
- Health checks `/health/live` y `/health/ready` usados por compose y Kubernetes.
- Imagen etiquetada con el SHA del commit, publicada en GHCR (ADR 0019).
- Migraciones: contenedor / comando separado (`api migrate`) antes del despliegue en producción. En dev se aplican al arrancar.

## Alternativas consideradas

- **Varios archivos compose (dev, test, prod).** Se duplica configuración. Perfiles son suficientes.
- **.NET Aspire AppHost como orquestador de dev.** Atractivo, pero agrega otra capa. Se puede adoptar después sin cambiar la API.

## Camino de escalamiento

1. Docker Compose en un servidor.
2. Kubernetes: un Deployment por Host, HPA, Helm chart por servicio, PostgreSQL gestionado (o operador CloudNativePG, Apache 2.0, CNCF), Keycloak Operator.
3. Gateway (YARP) cuando haya más de un Host.
