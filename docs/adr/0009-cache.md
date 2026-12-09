# 0009. Caché con HybridCache, Redis opcional

- **Estado:** Propuesto
- **Fecha:** 2026-12-09

## Contexto

Sin Redis por ahora. Al escalar a varias réplicas se necesita caché compartida.

## Decisión

- Usar **`HybridCache`** de .NET (estándar Microsoft): L1 en memoria hoy; L2 Redis se agrega por configuración, sin cambiar código.
- Claves siempre con tenant: `{tenantId}:{modulo}:{recurso}:{id}`. La plataforma ofrece el helper; nunca se arma la clave a mano.
- Invalidación por tags (`tenant:{id}`, `products`).
- Prohibido estado mutable estático o singletons con datos de negocio. Toda réplica debe poder morir sin pérdida.
- Locks distribuidos: advisory locks de PostgreSQL hoy, Redis después si hace falta.

## Alternativas consideradas

- **`IMemoryCache` directo.** No migra a Redis sin cambios.
- **Redis desde el inicio.** Infraestructura extra sin carga que lo justifique.

## Consecuencias

- Con L1 sola y varias réplicas, la invalidación no se propaga. Por eso Redis es obligatorio antes de escalar a más de 1 réplica con datos cacheados mutables (o TTL corto).

## Camino de escalamiento

Agregar Redis (o Valkey, fork open source) como L2 y backplane de invalidación.
