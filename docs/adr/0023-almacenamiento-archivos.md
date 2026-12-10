# 0023. Almacenamiento de archivos: R2 para imágenes, servicio Media con SeaweedFS para videos

- **Estado:** Propuesto
- **Fecha:** 2026-12-10

## Contexto

Imágenes de productos en Cloudflare R2. Videos en un servicio aparte con SeaweedFS, al inicio en el mismo servidor, migrable a otro servidor o proveedor en cualquier momento.

## Verificación de licencias y costo (2026-12)

- **Cloudflare R2:** servicio gestionado (no open source). Plan gratuito: 10 GB-mes, 1 M operaciones clase A y 10 M clase B al mes; **egress gratis siempre**. Luego USD 0,015 / GB-mes. API compatible con S3.
- **SeaweedFS:** núcleo **Apache 2.0**, gratuito. Existe una edición Enterprise de pago (Seaweed Data) con erasure coding configurable, auto-reparación y otras funciones de protección de datos. La versión open source es suficiente para empezar. Riesgo (ADR 0015): proyecto de una empresa con modelo open core, sin fundación. Mitigación: se usa **solo su API S3**, así que se puede reemplazar sin cambiar código.

## Decisión

- **Una sola abstracción**: `IObjectStorage` en `Ecommerce.Platform.Storage`, implementada con el cliente S3 (AWSSDK.S3, Apache 2.0) con endpoint configurable. R2 y SeaweedFS son solo dos configuraciones (`Storage:Images`, `Storage:Videos`).
- **Subida directa**: el cliente pide una URL prefirmada (presigned PUT) a la API; el archivo va directo al almacenamiento, no pasa por la API. La API valida tipo y tamaño máximo, y confirma la subida.
- **Claves**: `{tenantId}/{module}/{entityId}/{fileId}.{ext}`. La base de datos guarda la clave, nunca la URL completa. La URL pública se arma con el dominio configurado, así se puede cambiar de proveedor o CDN.
- **Imágenes**: bucket R2, lectura pública por dominio propio con caché de Cloudflare. Variantes de tamaño (miniaturas): Cloudflare Images o generación propia; se decide en la spec.
- **Videos**: **servicio `Media`** separado:
  - Se construye como módulo (`modules/Media/`) pero se despliega con su **propio Host** (`host/Ecommerce.Host.Media`) desde el inicio: primer caso real de ADR 0001 nivel 3.
  - Usa SeaweedFS (contenedor `seaweedfs` en el mismo servidor, volumen nombrado propio) por la API S3.
  - Entrega por URL prefirmada de lectura o por streaming HLS. Transcodificación (FFmpeg como proceso externo, no enlazado) se decide en su propia spec.
  - Comunica con otros módulos solo por `Contracts` y eventos (`VideoUploaded`, `VideoReady`).
- **Migración** de videos a otro servidor o proveedor: copiar el bucket con herramienta S3 estándar (`rclone`, MIT) y cambiar `Storage:Videos`. Sin cambio de código ni de base de datos.

## Consecuencias

- Positivo: cambiar R2, SeaweedFS, AWS S3, Backblaze o similar es configuración.
- Negativo: los videos ocupan disco del servidor al inicio; monitorear espacio y respaldar el volumen de SeaweedFS (ADR 0025).
- Archivos huérfanos (subidas no confirmadas): job de limpieza por prefijo y antigüedad.
