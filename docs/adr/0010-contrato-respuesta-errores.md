# 0010. Contrato de respuesta y errores

- **Estado:** Propuesto
- **Fecha:** 2026-12-09

## Contexto

Todas las APIs deben responder igual, sin que cada módulo lo decida.

## Decisión

- Errores con **Problem Details (RFC 9457)**, estándar HTTP, soportado nativamente por ASP.NET Core:

```json
{
  "type": "https://errors.ecommerce3/products/sku-duplicated",
  "title": "Duplicated SKU",
  "status": 409,
  "code": "Products.SkuDuplicated",
  "traceId": "00-...",
  "errors": { "sku": ["Products.SkuDuplicated"] }
}
```

- `code` estable `<Modulo>.<Error>`. El frontend traduce por `code` (i18n). Cada código se documenta en el `MODULE.md` de su módulo; los de plataforma en `docs/platform/api-contract.md` (ADR 0017).
- Éxito: el cuerpo es el recurso o la lista, sin envelope. Listas paginadas con forma fija `{ items, page, pageSize, total }`. Decidir en la spec si se usa envelope `{ data, meta }`; recomendación: sin envelope (estándar REST, menos acoplamiento).
- Handlers devuelven `Result<T>` (éxito o `Error`). Nunca `Results.*` ni excepciones para control de flujo. `Platform.Web` traduce `Result` a HTTP.
- Validación con **FluentValidation** (open source) traducida a ProblemDetails 400.
- Excepciones no controladas: 500 con ProblemDetails genérico, sin detalles internos, con `traceId`.
- OpenAPI generado por `Microsoft.AspNetCore.OpenApi`. Endpoints con `.WithName` y `.WithSummary`.
- Versionado de API por URL (`/api/v1/...`) con `Asp.Versioning`.

## Consecuencias

- Positivo: frontend y otros servicios tratan errores igual en todos los módulos.
- Negativo: mantener el catálogo de códigos al día (verificado por `scripts/verify-rules.sh`).
