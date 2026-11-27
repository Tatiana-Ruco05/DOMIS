# Portafolio funcional y plan de adaptación: CargaExpress → plataforma de domicilios

> Documento de trabajo. **No se toca la app actual.** Sirve para (1) inventariar todo lo que ya
> funciona en CargaExpress y (2) aterrizar la misma idea en un prototipo de domicilios con panel de
> control del negocio.
> Base: código y documentación de CargaExpress al 2026-11-24 (`docs/CONTEXTO_CARGAEXPRESS.md`).
> Si algo de este documento choca con el código, manda el código.

---

## 1. Resumen ejecutivo (para presentar)

**Qué es hoy CargaExpress.** App de fletes urbanos en Popayán: el cliente publica un envío con su
precio, los conductores cercanos ofertan, el cliente acepta y hay seguimiento en vivo hasta la
entrega, que se cierra con PIN. La plataforma cobra 10 % al conductor, que se acumula como deuda y
se paga por Nequi con comprobante.

**Qué se quiere construir.** Una plataforma de **domicilios**: el **negocio (el jefe)** envía
domicilios desde un **panel de control** y los **repartidores** los ven en su app, los toman y los
entregan. El cliente final recibe su pedido y puede seguirlo sin instalar nada.

**La buena noticia.** El 70 % del andamiaje ya está resuelto y probado: cuentas y registro,
verificación de documentos, mapas y ETA, tiempo real (Socket.IO + push), chat con filtro de
teléfonos, SOS, calificaciones, sanciones, panel de administración, métricas, respaldos y auditoría.
No se parte de cero: se reutiliza el motor y se cambia el corazón del negocio.

**Lo que hay que construir de verdad.**

| Nuevo | Por qué no sirve lo actual |
|---|---|
| **Panel del negocio** (crear pedidos, cola, asignar, métricas) | Hoy el "cliente" es una persona con app, no un negocio con equipo y operación diaria |
| **Pedido de domicilio** (recogida en negocio → entrega a cliente final) | Hoy el viaje es punto A → punto B con un solo destinatario ocasional |
| **Despacho multi-pedido** (varios pedidos por ruta) | Hoy un conductor hace un viaje a la vez |
| **Contraentrega y caja** (cobrar al recibir, cuadrar el dinero) | Hoy el pago es 100 % digital/por deuda |
| **Seguimiento para el cliente final sin app** (link/WhatsApp) | Hoy el seguimiento vive dentro de la app del cliente |
| **Tarifas por zona/distancia y liquidación al negocio** | Hoy el precio lo pone el cliente y la comisión es del conductor |

**Esfuerzo orientativo** (una persona/agente, sin integraciones externas): prototipo funcional
3-4 semanas; operación completa con dinero y cliente final, 8-12 semanas. Depende de las decisiones
del §15.

---

## 2. Ficha técnica de CargaExpress

| Parte | Carpeta | Tecnología | Publicación |
|---|---|---|---|
| App (cliente y conductor) | `cargaexpressgv` | Flutter (2 flavors: `cliente` y `conductor`) | Play (prueba cerrada) y APK |
| Servidor | `bakend-cargaexpress` | AdonisJS 6, PostgreSQL, Redis, Socket.IO | Railway |
| Panel web | `pagina_express` | React 19, Vite, react-router 7, axios, Leaflet | Vercel |

- Paquete Android: `co.cargaexpress.app` (cliente) y `co.cargaexpress.conductor`.
- Mapas y rutas: Mapbox. Push: FCM. Correo: Brevo (solo recuperación de contraseña).
- Comisión de la plataforma: 10 % al conductor.
- Roles: `cliente`, `conductor`, `admin`; **moderador** (por zona) y **líder** (conductor con
  permisos de grupo) son banderas.

---

## 3. Cómo funciona hoy, de punta a punta

### 3.1 Actores

| Actor | Qué hace | Dónde opera |
|---|---|---|
| **Cliente** | Pide el envío, oferta/acepta, sigue el viaje, confirma la entrega, califica | App Flutter |
| **Conductor** | Se conecta, ve solicitudes, oferta, recoge, entrega, cobra su ganancia | App Flutter |
| **Moderador** | Supervisa su zona: cierres, emergencias, tickets, verificaciones | Panel web |
| **Admin / gerencia** | Todo: personas, viajes, dinero, disputas, configuración, respaldos | Panel web |

### 3.2 Flujo del viaje (estados reales)

```
reservado → buscando_conductor/pendiente → aceptado → conductor_en_camino
→ conductor_llegada → en_curso → pendiente_confirmacion → finalizado
```

- En cualquier punto hasta `en_curso` puede pasar a `cancelado`.
- El cliente puede rechazar el cierre → `disputa` (solo la resuelve el admin).
- `sos` puede dispararse desde `aceptado`.

**Paso a paso operativo:**

1. El cliente crea el envío (origen, destino, quién recibe, precio, vehículo opcional, ahora o
   programado).
2. El servidor busca conductores: avisa a 3 km, a los 3 min amplía a 8 km, a los 5 min sugiere
   precio, a los 20 min pregunta al cliente si sigue esperando ("escalera de búsqueda").
3. Los conductores ofertan (la oferta vence a los ~28 s) y el cliente acepta una.
4. El conductor confirma llegada, toma **foto de recogida** e inicia el viaje.
5. El cliente sigue la ruta y el ETA en vivo.
6. Al llegar, el conductor cierra con el **PIN de 4 dígitos** que le dicta el cliente.
7. El cliente confirma la entrega (o la rechaza → disputa). Se califican mutuamente.
8. La comisión del 10 % queda como deuda del conductor; se paga por Nequi con comprobante.

### 3.3 Flujo del dinero (hoy)

```
Cliente paga al conductor (efectivo/acuerdo)
        ↓
Servidor registra la comisión del 10 % como deuda del conductor
        ↓
Conductor sube comprobante Nequi → esperando_confirmacion
        ↓
Admin confirma → cuenta activa otra vez
        ↓
Deuda > $100.000 → no puede conectarse ni ofertar (DEUDA_SUPERA_TOPE)
```

### 3.4 Inventario funcional por módulo

**Cliente (app)**

| Función | Estado | Reutilizable en domicilios |
|---|---|---|
| Registro paso a paso, Google, recuperación por código | Hecho | Sí, tal cual |
| Nuevo envío con mapa, rutas, favoritas, programar | Hecho | Se adapta (pedido con productos/notas) |
| Búsqueda con escalera, ofertas recibidas | Hecho | Se reemplaza por despacho directo |
| Rastreo con mapa, ETA, llamada, chat | Hecho | Sí |
| Confirmar entrega + PIN + calificar | Hecho | Sí (PIN/OTP al cliente final) |
| Mis envíos, detalle, cancelar, reservas | Hecho | Se adapta a "Mis pedidos" |
| Soporte, tickets, SOS, perfil, pagos | Hecho | Sí |
| Cuenta de empresa (equipo, código, gastos) | Hecho | **Base del panel del negocio** |

**Conductor (app)**

| Función | Estado | Reutilizable |
|---|---|---|
| Registro con documentos, vehículo, verificación | Hecho | Sí |
| Conectado/desconectado, ganancias del día | Hecho | Sí |
| Solicitudes disponibles, ofertar, mis ofertas | Hecho | Se reemplaza por "cola de pedidos" |
| Viaje en curso: llegada, foto, iniciar, cerrar con PIN | Hecho | Sí, con evidencia extra |
| Reservas y "pedir más plazo" | Hecho | Sí (pedidos programados) |
| Ganancias, PDF, deuda, comprobante | Hecho | Se adapta a liquidación/caja |
| Documentos, grupo, soporte, historial | Hecho | Sí |

**Panel web**

| Módulo | Quién | Reutilizable |
|---|---|---|
| Pendientes, emergencias, disputas, cancelaciones, tickets | Admin | Sí |
| Usuarios, clientes, conductores, verificaciones, moderadores | Admin | Sí |
| Viajes, ganancias, comisiones, pagos/comprobantes | Admin | Se adapta |
| Comunicación: avisos, comunicados, correos, encuestas | Admin | Sí |
| Configuración: pagos, cobertura, banner, escalera | Admin | Se adapta a tarifas/zonas |
| Respaldos, métricas, auditoría | Admin | Sí |
| Centro de control del moderador por zona | Moderador | Base del operador de zona |
| Portal del cliente con mapa en vivo | Cliente | Base del portal del negocio |

### 3.5 Reglas de negocio ya resueltas (no hay que reinventarlas)

- **Antifraude geográfico:** radios de 1 km para recoger, iniciar y cerrar; cierre lejos exige
  justificación y queda marcado; ubicación con menos de 180 s; ofertas solo a menos de 20 km.
- **PIN de entrega** y confirmación del cliente; a los 10 min sin respuesta se avisa al moderador.
- **Ofertas** con vencimiento, monto final = oferta aceptada (el servidor ignora montos del cliente).
- **Chat** que bloquea teléfonos, correos y "WhatsApp/Telegram".
- **Sanciones** (advertencia, cobro, suspensión, bloqueo) con motivo, apelación y push.
- **Cuenta:** edad mínima 18, archivar en vez de borrar, 6 meses de inactividad.
- **Zonas** normalizadas para moderadores y cobertura.
- **Idempotencia** en acciones críticas (clave por acción) y renovación de token compartida.

### 3.6 Arquitectura técnica (lo que se hereda)

- **Servidor por capas:** controladores → servicios → modelos Lucid; validadores VineJS;
  middleware de auth/rol/rate-limit/idempotencia.
- **Estado del viaje** centralizado en `trip_state_machine.ts` (una sola fuente de verdad).
- **Tiempo real:** Socket.IO con salas por usuario, cliente, conductor, zona, admin y viaje.
- **Tareas programadas:** un tick cada 60 s (reservas, avisos, deudas, búsqueda, archivado) y otro
  cada 30 s (vencimiento de ofertas). Respaldo diario a Google Drive a las 3 a.m.
- **App:** contratos puros espejo del servidor, `ApiException` con código, sondeos de respaldo
  porque el socket muere en segundo plano.
- **Web:** rutas protegidas por área, axios con refresh, mapa Leaflet.

### 3.7 Notificaciones y respaldo (importante para domicilios)

- **Push FCM** con `data {tipo, viajeId}` y prioridad alta; deja bandeja en la app.
- **Sondeos:** ofertas 5 s, chat 4-5 s, posición/ruta 8 s, viaje activo 20 s, GPS 10 s.
- **Correo** solo para recuperación de contraseña.
- Esto se hereda tal cual; en domicilios se agrega **WhatsApp/SMS para el cliente final**.

### 3.8 Calidad y operación

- ~840 pruebas Flutter, ~660 pruebas de servidor, `tsc` y `flutter analyze` limpios.
- Métricas de admin, auditoría de acciones, respaldos automáticos, `/health` con estado.
- Regla del proyecto: nada sale a producción sin probarlo en vivo.

---

## 4. El modelo de domicilios que se busca

### 4.1 Diferencia central

| CargaExpress (flete) | Domicilios (propuesto) |
|---|---|
| El **cliente** (persona) publica y pone precio | El **negocio (jefe)** envía pedidos con tarifa calculada |
| Conductores **ofertan** y el cliente elige | Repartidores **toman** el pedido (o el jefe asigna) |
| Un viaje a la vez | Varios pedidos por ruta |
| Pago acordado con el conductor | Tarifa de la plataforma + contraentrega opcional |
| Seguimiento para el cliente | Seguimiento para el negocio **y** para el cliente final |
| Comisión al conductor | Cobro al negocio (o comisión al repartidor) |

### 4.2 Actores del nuevo modelo

| Actor | Qué hace | Dónde opera |
|---|---|---|
| **Negocio / jefe** | Crea pedidos, ve la cola, asigna o deja que tomen, revisa métricas y paga | **Panel de control** (web primero, app después) |
| **Operador del negocio** | Empleado del jefe que despacha (mismos permisos limitados) | Panel |
| **Repartidor** | Ve pedidos cercanos, los toma, recoge, entrega, cobra contraentrega | App |
| **Cliente final** | Recibe el pedido y lo sigue | Link/WhatsApp, **sin app** |
| **Operación de la plataforma** | Negocios, repartidores, zonas, tarifas, disputas, liquidaciones | Panel admin |
| **Supervisor de zona** | Como el moderador actual: vigila su ciudad | Panel de zona |

> Nota de alcance: "el domiciliario, o sea el jefe" se interpreta como **el negocio que envía**.
> Los repartidores son quienes ven y toman. Confirmar en §15.

### 4.3 Flujo propuesto de punta a punta

```
NEGOCIO crea pedido (cliente final, dirección, productos, valor, contraentrega, hora)
        ↓
Servidor calcula tarifa (zona/distancia) y publica el pedido
        ↓
Repartidor cercano lo ve en su cola → lo TOMA (o el jefe lo ASIGNA)
        ↓
Repartidor va al negocio → marca "recogido" + foto
        ↓
Cliente final recibe aviso con link de seguimiento
        ↓
Repartidor entrega → PIN/OTP o firma + foto → cobra contraentrega si aplica
        ↓
Pedido cerrado → se liquida al negocio/repartidor → se califica
```

### 4.4 Tres modelos de asignación (comparar y elegir)

| Modelo | Cómo funciona | Pros | Contras | Recomendación |
|---|---|---|---|---|
| **A. Toma el primero** | El pedido se publica con tarifa fija; el primer repartidor que lo acepta se lo queda | Simple, rápido, sin fricción; ideal para domicilios | Puede quedar sin tomar en horas pico | **Base del MVP** |
| **B. Ofertas (hoy)** | Varios repartidores proponen precio | Bueno para cargas especiales | Lento para comida/paquetería; el negocio no controla el precio | Solo para pedidos especiales |
| **C. Asignación del jefe** | El jefe elige al repartidor (propio o de plataforma) | Control y confianza; útil con repartidores fijos | Depende de que el jefe esté pendiente | **Complemento obligatorio** |

**Recomendación:** A por defecto + C siempre disponible + B apagado. El jefe puede tener
"repartidores preferidos" que reciben el pedido primero (reutiliza la idea de conductores favoritos).

### 4.5 Tres modelos de cobro (comparar y elegir)

| Modelo | Quién paga | Cómo | Pros | Contras |
|---|---|---|---|---|
| **A. Tarifa al negocio** | El negocio | Prepago o factura semanal/mensual; la plataforma retiene su comisión | Ingreso estable; el repartidor no adelanta dinero | Exige pasarela o conciliación manual |
| **B. Comisión al repartidor (hoy)** | El repartidor | 10-20 % de cada domicilio, como deuda con comprobante | Ya está construido | El repartidor siente el costo; difícil de escalar |
| **C. Mixto** | Negocio paga tarifa + propina al repartidor | La plataforma cobra al negocio y le paga al repartidor | Alinea a todos | Más contabilidad |

**Recomendación:** C. El negocio paga una tarifa por domicilio (ej. $5.000-$8.000 urbano, según
zona/distancia), de ahí sale el pago del repartidor y la comisión de la plataforma; la propina es
opcional y 100 % para el repartidor. Dejar B como opción para repartidores independientes.

### 4.6 Reglas nuevas del negocio

- **Tarifa** por zona/distancia/vehículo, configurable por ciudad; recargo por hora pico, lluvia o
  pedido urgente; tarifa mínima.
- **Contraentrega:** el repartidor cobra en efectivo/datáfono; el sistema registra el monto
  esperado y exige cuadre al final del turno.
- **Multi-pedido:** el repartidor puede llevar 2-3 pedidos si la ruta lo permite; cada uno con su
  evidencia y su PIN.
- **Evidencias:** foto al recoger, foto al entregar y firma/PIN del receptor. En domicilios es más
  importante que en fletes.
- **Intentos fallidos:** cliente ausente → reintento, devolución al negocio y cobro de la
  devolución (regla a definir).
- **Horarios y turnos** del negocio y de los repartidores.
- **Incidencias:** producto dañado, faltante, dirección errada, demora → ticket con evidencia.
- **Calificación** del repartidor por el negocio y por el cliente final; insignias.

---

## 5. Panel de control del jefe (el corazón del pedido)

Es la pieza que hoy no existe. Se construye como **panel web** (mismo stack del panel actual) y
luego una versión móvil simplificada.

### 5.1 Tablero (pantalla de inicio)

- Pedidos de hoy: creados, en curso, entregados, fallidos, cancelados.
- Mapa en vivo con repartidores y pedidos.
- Tiempo promedio de asignación y de entrega.
- Recaudo de contraentrega del día y pendiente de liquidar.
- Alertas: pedidos sin repartidor hace X min, pedidos retrasados, incidencias abiertas.
- Repartidores conectados (propios y de plataforma) en la zona.

### 5.2 Crear pedido

- **Cliente final:** nombre, teléfono, dirección (con mapa y "usar mi ubicación"), referencias.
- **Pedido:** descripción/productos, cantidad, valor declarado, notas para el repartidor.
- **Entrega:** ahora o programada; ventana de tiempo; prioridad.
- **Cobro:** ya pagado / contraentrega (monto a cobrar) / pago en línea.
- **Propina** opcional.
- **Repetir pedido** de un cliente frecuente en 2 toques.
- **Carga masiva** por CSV y (fase posterior) integración con WhatsApp/POS.

### 5.3 Cola y asignación (tablero tipo kanban)

```
Pendiente → Asignado → En camino al negocio → Recogido → En camino al cliente → Entregado
                                                                    ↘ Fallido / Devuelto
```

- Asignar / reasignar / cancelar con motivo.
- "Tomar el más cercano" automático o manual.
- Ver el detalle y el mapa de cada pedido.
- Chat con el repartidor (reutiliza el chat filtrado).
- Historial de eventos por pedido (quién, qué y cuándo).

### 5.4 Repartidores

- Propios del negocio (bandera) y de la plataforma.
- Disponibilidad, zona, turno, vehículo, calificación, documentos al día.
- Rendimiento: pedidos, tiempo promedio, entregas fallidas, calificación.
- Repartidores preferidos y bloqueados.

### 5.5 Clientes y direcciones frecuentes

- Base de clientes del negocio con historial.
- Direcciones guardadas con mapa y referencias.
- Etiquetas (oficina, casa, conjunto) y horarios de atención.

### 5.6 Reportes

- Por día/semana/mes: pedidos, ingresos, contraentrega, propinas, tiempos.
- Por repartidor, por zona y por tipo de pedido.
- Exportar CSV/PDF (reutiliza el patrón de PDF de ganancias).
- Comparativo y metas.

### 5.7 Configuración y equipo

- Usuarios del negocio y permisos (dueño, despachador, solo lectura).
- Sucursales (multi-local).
- Zonas de cobertura y tarifas.
- Horarios, días cerrados, capacidad máxima.
- Métodos de pago aceptados.

### 5.8 Liquidación y facturación

- Cuenta por cobrar del negocio (pedidos, tarifas, comisión, propinas).
- Estado de cuenta y facturas.
- Liquidación a repartidores y descuentos.
- Conciliación de contraentrega (efectivo vs sistema).

---

## 6. App del repartidor (adaptación de la app del conductor)

| Actual | Adaptación |
|---|---|
| Inicio con Conectado/Desconectado y ganancias | Igual + "mi caja" (efectivo que lleva) |
| Solicitudes disponibles con ofertas | **Cola de pedidos** con tarifa ya calculada y botón "Tomar" |
| Un viaje a la vez | Lista de pedidos activos (multi-pedido) y ruta ordenada |
| Llegada → foto de recogida → iniciar → cerrar con PIN | Igual + "recogido en negocio" y "entregado a cliente final" |
| Cierre con PIN | PIN/OTP del cliente final o firma en pantalla |
| Ganancias y deuda | Ganancias del día/semana + liquidación de caja |
| Documentos y verificación | Igual (SOAT, licencia, antecedentes) |
| SOS, chat, soporte, historial | Igual |

---

## 7. Seguimiento para el cliente final (sin app)

Tres niveles, de menor a mayor costo:

1. **Link público con token** (`/seguir/:token`) que muestra estado, repartidor (nombre/foto) y mapa.
   Barato, reutiliza el mapa y el ETA que ya existen.
2. **WhatsApp transaccional** con avisos ("Tu pedido salió", "Está cerca", "Entregado") y el link.
   Requiere proveedor (Meta Cloud API o Twilio) y tiene costo por mensaje.
3. **SMS** como respaldo para clientes sin WhatsApp.

**Recomendación:** link en el MVP; WhatsApp en fase 2; SMS solo si el negocio lo pide.

---

## 8. Panel de la plataforma (gerencia)

Se reutiliza el panel actual y se le agregan:

- **Negocios:** alta, verificación, contratos, tarifas por negocio, estado de cuenta.
- **Repartidores:** alta, documentos, zonas, sanciones, liquidaciones.
- **Operación:** pedidos, incidencias, disputas, cancelaciones.
- **Dinero:** tarifas, comisiones de la plataforma, liquidaciones, contraentrega, facturación.
- **Zonas y tarifas** por ciudad.
- **Comunicación:** avisos a negocios y repartidores.
- **Métricas:** pedidos, tiempos, cumplimiento, ingresos, retención de negocios.
- **Auditoría y respaldos:** igual que hoy.

---

## 9. Mapa de reutilización

| Pieza actual | Destino | Acción |
|---|---|---|
| Auth, Google, OTP, perfiles | Ambos | **Se queda** |
| Registro y verificación de conductores | Repartidores | **Se queda** (documentos, SOAT, antecedentes) |
| Mapa, rutas y ETA (Mapbox) | Pedidos | **Se queda** |
| Socket.IO, push FCM, sondeos | Pedidos | **Se queda** |
| PIN de entrega | Cliente final | **Se queda** (o se cambia por OTP) |
| Foto de recogida/entrega | Pedidos | **Se queda y se amplía** (firma, evidencia) |
| Chat con filtro de teléfonos | Negocio↔repartidor | **Se queda** |
| SOS | Ambos | **Se queda** |
| Calificaciones, sanciones, apelación | Ambos | **Se queda** |
| Moderador por zona | Supervisor | **Se adapta** |
| Cuenta de empresa | **Negocio** | **Se convierte en el panel del jefe** |
| Reservas y programación | Pedidos programados | **Se adapta** |
| Escalera de búsqueda y ofertas | — | **Se descarta** (sustituida por despacho directo) |
| Deuda del conductor + Nequi | Repartidor/comisión | **Se adapta** a liquidación y caja |
| Ayuda por piso | Domicilios en edificio | **Se queda** |
| Vehículos (Piaggio/Furgón/Camioneta) | Moto/bici/carro | **Se adapta** |
| Estilos 3D, intermunicipal, líder | — | **Se descarta** en el MVP |
| Métricas, auditoría, respaldos, health | Plataforma | **Se queda** |
| Portal web del cliente | Portal del negocio | **Se adapta** |

---

## 10. Modelo de datos propuesto (borrador)

| Tabla | Para qué |
|---|---|
| `negocios` | Nombre, NIT, contacto, estado, tarifa, logo |
| `sucursales` | Dirección, zona, horario, capacidad |
| `usuarios_negocio` | Vínculo usuario ↔ negocio, rol (dueño/despachador/lectura) |
| `repartidores` | Vehículo, documentos, zona, calificación, tipo (propio/plataforma) |
| `clientes_finales` | Nombre, teléfono, direcciones frecuentes (por negocio) |
| `pedidos` | Negocio, sucursal, cliente final, origen, destino, estado, tarifa, contraentrega, propina |
| `pedido_items` | Detalle de productos/descripción |
| `pedido_eventos` | Historial: creado, asignado, recogido, entregado, fallido |
| `asignaciones` | Pedido ↔ repartidor, aceptado/forzado, tiempos |
| `evidencias` | Fotos, firma, OTP, coordenadas |
| `zonas` | Polígono/ciudad, tarifa base, recargos |
| `tarifas` | Reglas por zona/distancia/vehículo/hora |
| `recaudos_contraentrega` | Monto esperado, cobrado, diferencia, turno |
| `liquidaciones` | Negocio y repartidor, periodo, estado |
| `incidencias` | Tipo, evidencia, resolución |
| `calificaciones` | Negocio→repartidor, cliente final→repartidor |

Reutiliza de CargaExpress: `users`, `conductores`, `notificaciones`, `tickets`, `disputas`,
`configuracion_plataforma`, `sanciones`, `auditoria`, `respaldos`.

---

## 11. API propuesta (borrador)

**Negocio (panel)**
- `POST /api/negocios` · `GET/PUT /api/negocios/:id` · `GET /api/negocios/:id/metricas`
- `GET/POST /api/negocios/:id/sucursales`
- `GET/POST /api/negocios/:id/usuarios`
- `GET/POST /api/negocios/:id/clientes` (clientes finales y direcciones)
- `POST /api/negocios/:id/pedidos` · `GET /api/negocios/:id/pedidos?estado&fecha`
- `PUT /api/pedidos/:id/asignar` · `PUT /api/pedidos/:id/reasignar` · `PUT /api/pedidos/:id/cancelar`
- `GET /api/negocios/:id/liquidaciones`

**Repartidor (app)**
- `GET /api/repartidor/pedidos-disponibles?lat&lng&zona`
- `POST /api/pedidos/:id/tomar`
- `PUT /api/pedidos/:id/recoger` · `PUT /api/pedidos/:id/en-camino`
- `POST /api/pedidos/:id/entregar` (PIN/OTP, foto, firma)
- `POST /api/pedidos/:id/fallido` (motivo, evidencia)
- `GET /api/repartidor/caja` · `POST /api/repartidor/caja/cuadre`
- `GET /api/repartidor/ganancias`

**Seguimiento**
- `GET /api/publico/seguir/:token` (estado + posición, sin datos sensibles)

**Plataforma (admin)**
- `GET/POST /api/admin/negocios` · `PUT /api/admin/negocios/:id/estado`
- `GET/POST /api/admin/tarifas` · `GET/POST /api/admin/zonas`
- `GET /api/admin/liquidaciones` · `PUT /api/admin/liquidaciones/:id/confirmar`
- `GET /api/admin/metricas` (ya existe, se amplía)

**Tiempo real (socket):** `pedido:creado`, `pedido:tomado`, `pedido:estado`, `pedido:reasignado`,
`repartidor:ubicacion`, `caja:actualizada`.

---

## 12. Inventario de pantallas del prototipo

**Panel del negocio (web)**
1. Login del negocio
2. Tablero / inicio
3. Crear pedido
4. Cola de pedidos (kanban + mapa)
5. Detalle de pedido (mapa, chat, eventos)
6. Repartidores
7. Clientes y direcciones
8. Reportes
9. Configuración (sucursales, tarifas, equipo)
10. Liquidaciones

**App del repartidor**
1. Registro y verificación
2. Inicio (conectado, caja, ganancias)
3. Cola de pedidos disponibles
4. Detalle del pedido / tomar
5. Pedido activo (recoger → entregar)
6. Evidencias (foto, firma, PIN)
7. Caja y cuadre
8. Ganancias
9. Historial, soporte, SOS, perfil

**Seguimiento del cliente final**
1. Página pública de seguimiento (link)

**Plataforma**
1. Negocios
2. Repartidores
3. Pedidos e incidencias
4. Tarifas y zonas
5. Liquidaciones y facturación
6. Métricas, auditoría, respaldos

---

## 13. Fases del prototipo

| Fase | Alcance | Resultado |
|---|---|---|
| **F0. Esqueleto (3-4 semanas)** | Auth, negocio crea pedido, repartidor ve y toma, estados, mapa, foto, PIN, push | Flujo completo de un pedido sin dinero |
| **F1. Panel del jefe** | Tablero, cola kanban, asignar/reasignar, clientes frecuentes, reportes básicos | El negocio ya opera solo |
| **F2. Dinero** | Tarifas por zona/distancia, contraentrega, caja, liquidaciones | Operación rentable y controlada |
| **F3. Cliente final** | Link de seguimiento + WhatsApp transaccional | Experiencia completa |
| **F4. Escala** | Multi-sucursal, multi-ciudad, integraciones (POS/WhatsApp), API para negocios | Producto vendible a cadenas |

**Regla para el prototipo:** cada fase se prueba en vivo antes de pasar a la siguiente; nada de
"funciona en teoría".

---

## 14. Riesgos y costos a tener en cuenta

| Riesgo | Impacto | Mitigación |
|---|---|---|
| El negocio no tiene repartidores disponibles en hora pico | Pedidos sin tomar | Repartidores de plataforma + asignación manual + recargo por urgencia |
| Contraentrega descuadra | Pérdida de dinero | Cuadre obligatorio por turno y bloqueo si hay faltante |
| WhatsApp/SMS tienen costo por mensaje | Costo variable | Link primero; WhatsApp solo en eventos clave |
| Mapas y geocodificación | Costo y calidad de direcciones | Mapbox ya integrado; validar direcciones al crear |
| Direcciones informales en Popayán | Entregas fallidas | Referencias, foto de fachada, "usar mi ubicación" |
| Repartidor como empleado vs independiente | Riesgo laboral | Contrato de prestación de servicios y reglas claras |
| Datos personales del cliente final | Legal (Ley 1581) | Política de tratamiento y consentimiento en el pedido |
| Un solo dev/agente y PC débil | Velocidad | Fases cortas y reutilizar todo lo posible |

---

## 15. Decisiones pendientes (con recomendación)

| # | Decisión | Opciones | Recomendación |
|---|---|---|---|
| 1 | ¿El "jefe/domiciliario" es el negocio que envía? | Sí / otra cosa | **Sí**: negocio con panel; repartidores toman |
| 2 | ¿Quién paga la plataforma? | Negocio / repartidor / mixto | **Mixto**: negocio paga tarifa, repartidor recibe + propina |
| 3 | ¿Cómo se asigna? | Toma el primero / ofertas / jefe asigna | **Toma el primero + asignación manual** |
| 4 | ¿El cliente final usa app? | Sí / no | **No**: link + WhatsApp |
| 5 | ¿Un negocio o muchos? | Una empresa / marketplace | **Marketplace multi-negocio** (escala) |
| 6 | ¿Contraentrega desde el inicio? | Sí / fase 2 | **Fase 2** |
| 7 | ¿Repartidores propios del negocio? | Sí / no | **Sí**, con bandera |
| 8 | ¿Ciudad y zona inicial? | Popayán / otra | **Popayán**, una zona piloto |
| 9 | ¿Integración con WhatsApp del negocio? | Ahora / después | **Después** del MVP |
| 10 | ¿Quién presta el servicio legalmente? | Persona / empresa | Definir antes de cobrar |

---

## 16. Glosario de equivalencias

| CargaExpress | Domicilios |
|---|---|
| Cliente | Negocio / jefe |
| Conductor | Repartidor / domiciliario |
| Viaje | Pedido / domicilio |
| Oferta | (se elimina; tarifa fija) |
| Recoger / iniciar | Recoger en el negocio / salir a entregar |
| Cerrar con PIN (cliente) | Entregar con PIN/OTP (cliente final) |
| Calificar conductor | Calificar repartidor (negocio y cliente) |
| Deuda del conductor | Liquidación / caja del repartidor |
| Moderador de zona | Supervisor de zona |
| Escalera de búsqueda | Despacho directo + recargo por urgencia |
| Reserva | Pedido programado |
| Cuenta de empresa | Cuenta de negocio (panel del jefe) |

---

## 17. Próximo paso

Para convertir este portafolio en un prototipo hay que cerrar cuatro decisiones:

1. Confirmar que el **negocio (jefe)** es quien envía los domicilios.
2. Definir quién paga: **negocio, repartidor o mixto** (recomendado: mixto).
3. Decidir si la **contraentrega** entra desde el inicio o en la fase 2.
4. Definir si se construye como **marketplace multi-negocio** o como una sola empresa.

Con esas respuestas se arma el alcance de la fase 0 y se reutiliza el código de CargaExpress que ya
está probado: cuentas, documentos, mapas, tiempo real, chat, SOS, calificaciones y panel de
administración.

**Siguiente entregable:** documento de alcance de la fase 0 (pantallas, endpoints y modelo de datos
exactos) y prototipo navegable del panel del negocio y de la app del repartidor.

> Documento preparado para revisión. No modifica la app actual.
