# 0022. Frontend con BFF (Backend for Frontend)

- **Estado:** Propuesto
- **Fecha:** 2026-12-10

## Contexto

El patrón BFF es la recomendación actual del IETF para aplicaciones en navegador (*OAuth 2.0 for Browser-Based Applications*): los tokens nunca llegan al navegador.

## Decisión

- Un BFF por tipo de frontend:
  - `Ecommerce.Bff.Admin`: panel del staff (tenants, Keycloak Organizations).
  - `Ecommerce.Bff.Store`: tienda de compradores (mecanismo de identidad de compradores pendiente, ADR 0003).
  - Se empieza solo con el que necesite el primer módulo real.
- El BFF:
  - hace el flujo OIDC Authorization Code + PKCE con Keycloak como cliente confidencial;
  - guarda los tokens del lado del servidor y entrega al navegador solo una cookie `HttpOnly`, `Secure`, `SameSite=Strict`;
  - reenvía las llamadas a la API con el access token (YARP, MIT);
  - protege contra CSRF (header anti-forgery obligatorio en métodos que modifican);
  - puede agregar respuestas de varios módulos para una pantalla, sin lógica de negocio.
- Librerías: ASP.NET Core (`Microsoft.AspNetCore.Authentication.OpenIdConnect`, cookies) + YARP. **No** Duende BFF (licencia comercial, ADR 0015).
- Sesiones del BFF: tickets de cookie guardados en el servidor (`ITicketStore`) sobre PostgreSQL hoy, Redis al escalar (ADR 0009).
- Ubicación: `bff/Ecommerce.Bff.<Name>/`. Imagen Docker propia; en Compose corre junto a la API.
- El framework del frontend (React, Angular, etc.) se decide en otro ADR; el BFF no depende de él.

## Consecuencias

- Positivo: XSS no puede robar tokens. Estándar recomendado para banca y salud.
- Positivo: la API sigue siendo un resource server puro y la consumen también clientes máquina.
- Negativo: un proceso más. Mitigado: es delgado y sin estado propio salvo sesiones.
- Modo Standalone: el frontend en desarrollo puede apuntar directo a la API con `DevAuthHandler`, sin BFF.
