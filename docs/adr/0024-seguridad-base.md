# 0024. Seguridad base: OWASP ASVS nivel 2

- **Estado:** Propuesto
- **Fecha:** 2026-12-10

## Decisión

- Checklist de referencia: **OWASP ASVS 5 nivel 2** (estándar usado también en banca). Cada spec con `[crítico]` revisa los requisitos ASVS que aplican.
- Controles de plataforma (todos nativos de ASP.NET Core u open source):
  - HTTPS obligatorio y HSTS; TLS terminado en el reverse proxy (ADR 0025).
  - Rate limiting (`Microsoft.AspNetCore.RateLimiting`) por usuario e IP; más estricto en endpoints anónimos.
  - CORS: solo los orígenes de los BFF; la API no es llamada directo desde navegadores en producción (ADR 0022).
  - Headers de seguridad: `Content-Security-Policy` en el BFF, `X-Content-Type-Options`, `Referrer-Policy`.
  - Límite de tamaño de request; los archivos no pasan por la API (ADR 0023).
  - **Data Protection keys** persistidas en PostgreSQL y compartidas entre réplicas.
  - Validación de entrada en todo endpoint (ADR 0010); consultas siempre parametrizadas.
- **Log de auditoría de negocio**: tabla `platform.audit_log` (quién, tenant, qué entidad, acción, cuándo, cambios sin datos sensibles), escrita por la plataforma desde los handlers que lo declaren. Retención a definir.
- **Cadena de suministro**: SBOM CycloneDX en CI, Dependabot, Trivy, gitleaks, acciones fijadas por SHA (ADR 0019).
- **Datos personales**: mínimos, nunca en logs (regla 14), derecho de borrado de compradores a diseñar con el ADR de compradores. Cumplimiento de leyes de datos personales: ADR 0027 (GDPR como línea base).

## Consecuencias

- La mayoría son configuración de plataforma: se implementan una vez y los módulos los heredan.
