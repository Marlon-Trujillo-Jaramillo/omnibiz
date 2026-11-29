# OmniBiz — siguientes pasos

Propuestas (2026-11-29), sin implementar. Ordenadas por valor para el tendero.

## 1. Sincronización opcional entre dispositivos

**Problema:** hoy todo vive en un teléfono. Una tienda con dos cajas, o el dueño que quiere ver las
ventas desde la casa, no puede.

**Principio:** offline primero sigue siendo la regla. La sincronización es opcional y nunca bloquea
una venta.

- **Modelo:** cada escritura local genera un evento en una tabla `outbox` local (mismo patrón que el
  outbox de Lavadero) con id único (UUIDv7), dispositivo y reloj lógico.
- **Transporte:** al haber señal, se suben los eventos pendientes y se bajan los de otros
  dispositivos. Backend mínimo (Serverpod o Spring Boot) que solo guarda y reparte eventos cifrados
  de punta a punta: el servidor no puede leer las ventas.
- **Conflictos:** stock y deudas se reconstruyen como suma de movimientos (no se sobrescriben
  totales), así dos cajas vendiendo a la vez convergen sin perder unidades. Datos de catálogo:
  última escritura gana, con historial.
- **Pruebas:** dos bases en memoria que venden sin conexión y luego sincronizan; el stock final debe
  coincidir con el de una sola caja que hubiera hecho todas las ventas.

## 2. POS electrónico de la DIAN (tiendas formalizadas)

**Antes de construir:** confirmar con un contador la resolución vigente, el calendario por grupo de
contribuyente y el tope en UVT para emitir documento POS frente a factura electrónica. No se
encontró una fuente oficial de 2026 con el calendario.

- Integrarse con un **proveedor tecnológico** autorizado (API), no firmar documentos ante la DIAN
  directamente.
- Opcional por tienda: muchas tiendas de barrio no están obligadas.
- Requiere conexión para transmitir: la venta se registra offline y el documento se transmite en
  cola cuando hay señal (reutiliza la cola de la sincronización).

## 3. Mejoras pequeñas de alto uso

- **QR de Bre-B:** permitir cargar la imagen del QR que da el banco y mostrarla junto a la llave.
- **Estado de cuenta del fiado en PDF** para compartir por WhatsApp.
- **Pedido sugerido al proveedor** con stock mínimo y ventas recientes.
- **Impresora térmica Bluetooth (58 mm)** para el recibo.
