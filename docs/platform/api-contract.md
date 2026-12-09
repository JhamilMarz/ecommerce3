# Contrato de API

Decisión: ADR 0010.

## Éxito

- Cuerpo = recurso o lista, sin envelope.
- Listas paginadas: `{ "items": [], "page": 1, "pageSize": 20, "total": 0 }`.
- `POST` que crea: 201 con `Location`.
- Versionado por URL: `/api/v1/...`.

## Error: Problem Details (RFC 9457)

```json
{
  "type": "https://errors.ecommerce3/<module>/<name-kebab>",
  "title": "...",
  "status": 409,
  "code": "Products.SkuDuplicated",
  "traceId": "00-...",
  "errors": { "sku": ["Products.SkuDuplicated"] }
}
```

- `code` es estable; el frontend traduce por `code`.
- 500: ProblemDetails genérico con `traceId`, sin detalles internos.

## Códigos de error de plataforma

| Código | HTTP | Cuándo |
|--------|------|--------|
| `Platform.Unauthenticated` | 401 | Sin token o token inválido |
| `Platform.Forbidden` | 403 | Falta el permiso requerido |
| `Platform.AmbiguousTenant` | 403 | El token trae más de una organización |
| `Platform.TenantMissing` | 403 | El token no trae organización |
| `Platform.ValidationFailed` | 400 | Validación de entrada |
| `Platform.NotFound` | 404 | Ruta inexistente |
| `Platform.ConcurrencyConflict` | 409 | `xmin` cambió |
| `Platform.Unexpected` | 500 | Excepción no controlada |

Los códigos de cada módulo están en su `MODULE.md`.
