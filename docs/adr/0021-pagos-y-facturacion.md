# 0021. Sin pasarela de pagos ni facturación electrónica

- **Estado:** Propuesto
- **Fecha:** 2026-12-10

## Decisión

- **Sin pasarela de pagos.** El sistema no procesa ni recibe datos de tarjetas. El pago se registra como un estado del pedido (por ejemplo: pendiente, confirmado por staff) con un método declarado (efectivo, transferencia, otro). El detalle lo define el ADR o spec del módulo de pedidos.
- **Nunca** se almacenan números de tarjeta, CVV ni credenciales bancarias. Esto deja al sistema fuera del alcance de PCI DSS.
- **Sin facturación electrónica** por ahora. No se modelan documentos tributarios.
- **Dinero:** `numeric(18,2)` en base de datos, `decimal` en .NET, más código de moneda ISO 4217 (`char(3)`) en toda tabla con montos. Redondeo `MidpointRounding.ToEven` (bancario) en un solo helper de plataforma. Una sola moneda por tenant al inicio.
- Comprobante de transferencia (imagen): se guarda con ADR 0023, acceso solo staff del tenant.

## Camino de evolución

- Pasarela futura: módulo `Payments` con un adaptador por proveedor detrás de `IPaymentGateway`, usando tokenización del proveedor. ADR nuevo.
- Facturación futura: módulo `Invoicing` que consume eventos `OrderPaid`. Depende del país; ADR nuevo.
- Para que ambos sean posibles sin reescribir: los pedidos publican eventos de integración desde el inicio (ADR 0008), y los montos guardan moneda.
