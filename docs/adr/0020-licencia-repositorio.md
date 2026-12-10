# 0020. Licencia del repositorio: todos los derechos reservados

- **Estado:** Propuesto
- **Fecha:** 2026-12-10

## Contexto

El repositorio es público (ADR 0019) por los beneficios gratuitos de GitHub. Sin archivo `LICENSE`, el estado legal es ambiguo para terceros.

## Decisión

- Licencia propietaria: **todos los derechos reservados**. Archivo `LICENSE` en la raíz.
- El código es visible, pero nadie puede usarlo, copiarlo, modificarlo ni distribuirlo sin permiso escrito.
- `SECURITY.md` con un canal privado para reportar vulnerabilidades (GitHub private vulnerability reporting).

## Consecuencias

- Los términos de servicio de GitHub permiten a cualquiera **ver y hacer fork dentro de GitHub** de un repositorio público. La licencia no puede impedir eso; sí impide cualquier otro uso.
- Las dependencias MIT, Apache 2.0 y BSD son compatibles con código propietario. AGPL no lo es si se modifica o se enlaza: otro motivo de ADR 0015.
- Secretos, datos de clientes y configuración de producción nunca entran al repositorio (ya regla de ADR 0019).
- Si el código debe ser privado en el futuro, pasar el repositorio a privado y revisar el costo de Actions y CodeQL (ADR 0019).
