# 0008. Comunicación entre módulos: contratos, eventos y outbox

- **Estado:** Propuesto
- **Fecha:** 2026-12-09

## Contexto

Sin Kafka ni RabbitMQ por ahora (eficiencia, infraestructura mínima). Debe ser posible agregarlos después sin reescribir módulos.

## Decisión

- **Consultas síncronas** entre módulos: interfaz en `<Modulo>.Contracts` (por ejemplo `IProductCatalog.GetByIds`), implementada en `Core`. Hoy es una llamada en proceso; al separar, la misma interfaz se implementa con un cliente HTTP.
- **Eventos de integración** (hechos ya ocurridos, `ProductCreated`): definidos en `Contracts`, serializables, inmutables, con `EventId`, `OccurredAt`, `TenantId` y versión.
- **Outbox transaccional en PostgreSQL**: el evento se guarda en la misma transacción que el cambio de negocio. Un despachador lo entrega a los consumidores.
- **Inbox / idempotencia**: cada consumidor registra `EventId` procesados. Todo consumidor es idempotente desde el día 1.
- Hoy el transporte es **en proceso** (PostgreSQL como cola). Mañana: Kafka o RabbitMQ cambiando solo la configuración del transporte.
- Herramienta propuesta: **Wolverine** (open source, MIT). Ofrece mediator, outbox / inbox sobre PostgreSQL, colas locales durables y transportes Kafka / RabbitMQ / Azure Service Bus. Evita escribir outbox propio.
- Los eventos de dominio internos de un módulo no salen del módulo.

## Alternativas consideradas

- **MediatR / MassTransit.** Pasaron a licencia comercial (2025). Rechazados.
- **Outbox propio.** Posible (tabla + `BackgroundService`), pero es reinventar. Solo si Wolverine no encaja tras el spike.
- **Kafka desde el inicio.** Infraestructura pesada sin carga que lo justifique.

## Consecuencias

- Positivo: consistencia eventual robusta sin broker.
- Negativo: el despachador sobre PostgreSQL limita el throughput (suficiente para mediana escala).
- Wolverine es una dependencia fuerte. Se aísla detrás de `Platform.Messaging` (`IEventPublisher`) para poder reemplazarla.

## Camino de escalamiento

| Escala | Transporte |
|--------|------------|
| Pequeña | En proceso + outbox PostgreSQL |
| Mediana | RabbitMQ (o mantener PostgreSQL con varias réplicas) |
| Grande | Kafka, con particionado por `TenantId` |

Impacto de agregar Kafka: configuración del transporte, tópicos por evento, esquema de serialización estable. Los handlers no cambian si son idempotentes y no dependen del orden global.
