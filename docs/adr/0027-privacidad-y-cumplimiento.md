# 0027. Privacidad y cumplimiento: América y Europa

- **Estado:** Propuesto
- **Fecha:** 2026-12-10

## Contexto

El sistema opera principalmente en América y Europa. Leyes de datos personales aplicables, entre otras:

| Región | Ley |
|--------|-----|
| Unión Europea / EEE | GDPR |
| Reino Unido | UK GDPR |
| Brasil | LGPD |
| Estados Unidos | CCPA / CPRA (California) y leyes estatales similares |
| Canadá | PIPEDA |
| México | LFPDPPP (2025) |
| Argentina, Chile, Colombia, Perú | Leyes 25.326, 21.719, 1581, 29733 |

Además, en la UE aplican a un ecommerce B2C: Directiva de derechos del consumidor (desistimiento de 14 días, precios con impuestos incluidos), ePrivacy (cookies) y European Accessibility Act (accesibilidad, desde junio 2025).

## Decisión

- **GDPR como línea base.** Es la más estricta; cumplirla cubre la mayor parte de las demás. Diferencias puntuales por país se agregan como configuración, no como código distinto.
- **Privacidad por diseño** (obligatoria en GDPR):
  - Datos personales mínimos. Cada `MODULE.md` marca qué columnas son datos personales (sección Datos, columna "Personal: sí/no").
  - Datos personales nunca en logs (regla 14), nunca en claves de almacenamiento ni URLs.
  - Retención definida por tipo de dato; job de borrado o anonimización.
- **Derechos del titular** (compradores y staff): acceso, rectificación, borrado, portabilidad (export JSON). La plataforma define `IPersonalDataProvider`: cada módulo con datos personales implementa exportar y anonimizar por `userId`. Un endpoint de plataforma orquesta la solicitud. Se diseña con el ADR de compradores.
- **Borrado**: anonimizar en lugar de borrar cuando el registro es necesario para otros fines (por ejemplo un pedido).
- **Cookies**: el BFF Store solo usa cookies estrictamente necesarias sin consentimiento; cualquier otra (analítica) requiere banner de consentimiento.
- **Residencia de datos**: el tenant tiene desde el inicio un campo `region` (`eu`, `americas`). Hoy todos los tenants viven en la misma base. Si un cliente o una ley exige residencia, la región permite mover tenants a una base o servidor regional (ADR 0004, camino de escalamiento) sin cambiar el modelo.
- **Hosting inicial en la UE** (ADR 0025): datos de europeos sin transferencia internacional; para América la latencia es aceptable en un ecommerce (se mitiga con Cloudflare y caché de imágenes en R2). Alternativa: proveedor certificado en el EU-US Data Privacy Framework.
- **Encargados del tratamiento**: firmar o aceptar el DPA (contrato de tratamiento) de cada proveedor: VPS, Cloudflare (R2, DNS), GitHub (solo código, sin datos personales). Mantener la lista en `docs/compliance/processors.md`.
- **Brechas**: runbook de notificación (72 h a la autoridad en GDPR) en `docs/runbooks/`.
- **Registro de actividades de tratamiento**: `docs/compliance/ropa.md`, actualizado cuando un módulo agrega datos personales.
- **Dinero y precios** (complementa ADR 0021): una moneda por tenant (ISO 4217); precios mostrados con impuestos incluidos donde la ley del consumidor lo exige. El cálculo de impuestos se decide con el módulo de pedidos; sin facturación electrónica.
- **Localización**: fechas en UTC en base de datos, zona horaria por tenant para mostrar; textos de error traducidos por el frontend vía `code` (ADR 0010). Contenido multiidioma de productos: se decide en el primer módulo real.
- **Accesibilidad**: frontends con objetivo WCAG 2.1 AA (requisito del EAA). Fuera del alcance del backend, se registra para el ADR del frontend.

## Consecuencias

- Costo bajo hoy: son reglas de diseño y documentos, no infraestructura.
- Asesoría legal recomendada antes de producción para textos legales (política de privacidad, términos, cookies) y para confirmar obligaciones por país.
