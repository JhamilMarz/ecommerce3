# 0026. Releases, versionado y migraciones sin downtime

- **Estado:** Propuesto
- **Fecha:** 2026-12-10

## Decisión

- Versionado **SemVer** de la aplicación. Tags `vX.Y.Z` disparan la imagen de release (ADR 0019).
- Changelog automático desde Conventional Commits con **release-please** (Apache 2.0).
- Despliegue: `pull` de la imagen con tag, migraciones, `up`. Rollback = volver al tag anterior.
- **Migraciones compatibles hacia atrás (expand / contract)**:
  1. Release N: agregar columna o tabla nueva (expand), el código escribe en ambas.
  2. Release N+1: el código deja de usar lo viejo.
  3. Release N+2: script que borra lo viejo (contract).
  - Nunca `DROP` ni `RENAME` en el mismo release que deja de usar la columna. Así el rollback de código siempre funciona.
- API: versión en URL (ADR 0010). Un cambio incompatible crea `v2`; `v1` se mantiene con fecha de retiro anunciada (header `Sunset`, RFC 8594).
- Eventos de integración: cambio incompatible = evento nuevo con sufijo `V2`; el viejo se publica hasta que no queden consumidores.
- Feature flags cuando hagan falta: estándar **OpenFeature** (CNCF) con proveedor simple sobre configuración.
