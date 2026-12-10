# 0025. Ambientes, hosting, backups y recuperación

- **Estado:** Propuesto
- **Fecha:** 2026-12-10

## Decisión

### Ambientes

| Ambiente | Dónde | Datos |
|----------|-------|-------|
| `dev` | Máquina local, Compose | Datos de prueba |
| `staging` | Mismo tipo de servidor que prod (puede ser más chico) | Datos de prueba, nunca copia de prod sin anonimizar |
| `prod` | Servidor propio (VPS) con Docker Compose | Reales |

- Misma imagen Docker en staging y prod; solo cambia la configuración.
- Configuración por variables de entorno; secretos en archivo `.env` del servidor con permisos 600 al inicio, gestor de secretos al pasar a Kubernetes.

### Hosting inicial (infraestructura mínima)

- 1 VPS Linux **en la UE** (ADR 0027) con Docker Compose: reverse proxy, API, BFF, Media, PostgreSQL, Keycloak, SeaweedFS.
- Reverse proxy: **Caddy** (Apache 2.0), TLS automático con Let's Encrypt.
- Cloudflare delante (DNS, proxy, WAF básico gratis); R2 para imágenes.
- Escalamiento: ADR 0012 (Kubernetes) y ADR 0001.

### Backups y recuperación

- PostgreSQL (bases `ecommerce` y `keycloak`): **pgBackRest** (MIT) con backup completo semanal, incremental diario y WAL continuo (point-in-time recovery). Copia fuera del servidor (bucket R2 dedicado, cifrado).
- SeaweedFS: replicación o sincronización del bucket de videos a un destino externo (`rclone`).
- R2: versionado de objetos activado.
- Objetivos iniciales: **RPO ≤ 15 min**, **RTO ≤ 4 h**.
- **Prueba de restauración mensual** en staging, documentada. Un backup no probado no cuenta.

### Operación

- Monitoreo: OpenTelemetry (ADR 0011) + health checks; alertas por disponibilidad, errores 5xx, latencia p95, disco y backups fallidos.
- SLO inicial: disponibilidad 99,5 % mensual, p95 < 300 ms en lectura.
- Runbooks en `docs/runbooks/`: restaurar backup, rotar secretos, rollback de release, disco lleno.
- Pruebas de carga antes de producción con **Gatling** o **JMeter** (Apache 2.0). No k6 (AGPL).
