# 0011. Observabilidad con OpenTelemetry

- **Estado:** Propuesto
- **Fecha:** 2026-12-09

## Decisión

- Estándar **OpenTelemetry** para trazas, métricas y logs. Los módulos usan `ILogger<T>` y `ActivitySource`; nunca un SDK de proveedor.
- Logs estructurados (JSON en contenedores). Enriquecidos por la plataforma con `traceId`, `tenantId`, `userId`, `module`.
- Standalone: consola. Integrated: exportador OTLP.
- Backend de observabilidad cuando se necesite (no hoy): stack open source Grafana (Loki, Tempo, Prometheus) o Seq para empezar simple. .NET Aspire Dashboard como opción liviana en desarrollo.
- Auditoría de negocio (quién cambió qué) no es log: va en tablas del módulo o de plataforma.
- Health checks `/health/live` y `/health/ready`.

## Alternativas consideradas

- **Serilog como API principal.** Popular, pero acopla los módulos. Puede usarse como proveedor detrás de `ILogger`.

## Camino de escalamiento

OpenTelemetry Collector como intermediario; cambiar de backend no toca código.
