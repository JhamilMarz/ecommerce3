# Plantilla de MODULE.md

Copiar a `modules/<Module>/MODULE.md`. Toda sección es obligatoria; si no aplica, escribir "Ninguno".

```markdown
# <Module>

## Propósito
Una frase.

## Límites
- Es dueño de: ...
- No es dueño de: ... (pertenece a <Otro>)

## Datos (schema `<schema>`)
| Tabla | Columna | Tipo | Restricción | Personal |
|-------|---------|------|-------------|----------|
Scripts: `db/001__...sql`, ...

## Permisos y roles
| Permiso | Roles que lo otorgan |
|---------|----------------------|

## Menú
| Key | LabelKey | Route | Padre | Permiso |
|-----|----------|-------|-------|---------|

## Endpoints
| Método | Ruta | Permiso | Respuestas |
|--------|------|---------|-----------|

## Códigos de error
| Código | HTTP | Cuándo |
|--------|------|--------|

## Eventos
- Publica: ...
- Consume: ... (y es idempotente por `EventId`)

## Contratos públicos
Interfaces en `Ecommerce.<Module>.Contracts` que otros módulos pueden usar.
```
