# 0001. Monolito modular preparado para microservicios

- **Estado:** Aceptado
- **Fecha:** 2026-12-09

## Contexto

El equipo quiere desarrollar solo negocio, con poca infraestructura al inicio y con la opción de separar módulos en servicios independientes (Docker / Kubernetes) cuando la carga lo justifique.

## Decisión

- Backend en **.NET 10 (LTS)**, un solo proceso (`src/Host`) que compone N módulos.
- Cada módulo vive en `modules/<Modulo>/` (estructura completa en ADR 0016) y se divide en proyectos:
  - `<Modulo>.Contracts`: interfaces públicas, DTOs y eventos de integración. Único proyecto que otro módulo puede referenciar.
  - `<Modulo>.Core`: dominio, casos de uso (handlers) y persistencia del módulo. Interno.
  - `<Modulo>.Api`: endpoints Minimal API y registro del módulo (`AddXxxModule`, `MapXxxEndpoints`).
- Un módulo nunca referencia `Core` ni `Api` de otro módulo. Se verifica con tests de arquitectura (NetArchTest o ArchUnitNET) y con `scripts/verify-rules.sh`.
- Un módulo nunca comparte tablas con otro (ver ADR 0007).
- El Host (`host/`) solo compone: configuración, plataforma, módulos. No contiene lógica de negocio.

## Alternativas consideradas

- **Microservicios desde el inicio.** Costo alto de infraestructura, red, despliegue y consistencia antes de tener carga. Rechazado.
- **Monolito en capas clásico (Controllers / Services / Repositories globales).** Rápido al inicio, pero los límites se pierden y la separación posterior es cara. Rechazado.

## Consecuencias

- Positivo: un solo despliegue, depuración simple, transacciones locales dentro de cada módulo.
- Positivo: separar un módulo = crear un Host que cargue solo ese módulo + cambiar el transporte de eventos (ADR 0008).
- Negativo: disciplina obligatoria. Sin tests de arquitectura los límites se degradan.
- No existen transacciones entre módulos. La consistencia entre módulos es eventual desde el día 1.

## Camino de escalamiento

1. Hoy: 1 Host, todos los módulos, 1 réplica.
2. Mediana escala: N réplicas del mismo Host detrás de un balanceador (requiere ADR 0009 con Redis y estado cero en memoria).
3. Gran escala: un Host por módulo caliente (por ejemplo `Host.Catalog`), comunicación por Kafka, base de datos propia por servicio si hace falta.
