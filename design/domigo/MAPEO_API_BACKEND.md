# DOMISMIG ↔ backend: qué existe y qué falta

> Revisado el 2026-11-27 contra la documentación pública del backend:
> `https://centraldomicilios-production.up.railway.app/swagger` (OpenAPI "Carga Express API" 1.0.0, ~300 rutas)
> y la vista `/docs`. Es el mismo backend de CargaExpress con rutas de domicilios agregadas.
>
> **Límite de esta revisión:** la documentación no describe el cuerpo ni la respuesta de varias rutas
> clave (`/api/admin/pedidos`, `/api/drivers/pedidos/{id}/tomar`, `confirm-pickup`, `confirm-arrival`,
> `delivery-photo`, `forgot-password`, `settings`). Lo marcado "por confirmar" necesita el código del backend
> o una respuesta de ejemplo.

Leyenda: ✅ existe y sirve · ⚠️ existe pero funciona distinto a lo pedido · ❌ no existe

## 1. Sesión y perfil

| Lo que necesita la app | Ruta del backend | Estado | Nota |
|---|---|---|---|
| Iniciar sesión | `POST /api/auth/login` `{email, password}` | ✅ | Ya lo usa la app actual (JWT + refresh). |
| Renovar sesión | `POST /api/auth/refresh-token` | ✅ | |
| Cerrar sesión | `POST /api/auth/logout` | ✅ | |
| Recuperar contraseña | `POST /api/auth/forgot-password` + `POST /api/auth/reset-password` | ⚠️ | El backend envía un **código** (la app actual pide correo + código + nueva contraseña). El diseño DOMISMIG dice "te enviamos un **enlace**". Hay que decidir: pantalla de código o cambiar el backend a enlace. |
| Perfil (nombre, correo, teléfono, foto, ID) | `GET /api/users/profile` | ⚠️ | Devuelve el usuario "con información del conductor". **Probablemente incluye la cédula** (el `PUT` la acepta). Regla DOMISMIG: no mostrarla nunca; lo ideal es que el backend no la envíe a esta app. |
| Foto de perfil | `POST /api/users/avatar` | ✅ | No es requerido en el diseño, pero existe. |
| Token para push (FCM) | `PUT /api/users/fcm-token` | ✅ | Falta `google-services.json` en el equipo para que la app reciba push. |

## 2. Disponibilidad, efectivo y ubicación

| Lo que necesita la app | Ruta | Estado | Nota |
|---|---|---|---|
| Conectado / Desconectado | `PUT /api/drivers/status` `{online: true/false}` | ✅ | Confirmar que desconectado = no recibe pedidos (regla DOMISMIG). |
| Ubicación en vivo | `PUT /api/drivers/location` | ✅ | |
| **Efectivo** (registrado, pagos en recogidas, disponible, fecha) | — | ❌ | No hay nada parecido. Hay que crearlo (ver traspaso §5.2). |

## 3. Pedidos nuevos y aceptación

| Lo que necesita la app | Ruta | Estado | Nota |
|---|---|---|---|
| La central crea el pedido | `POST /api/admin/pedidos` | ✅ | Cuerpo sin documentar (por confirmar). |
| La central edita / cancela / vuelve a avisar | `PATCH /api/admin/pedidos/{id}`, `POST …/cancelar`, `POST …/renotificar` | ✅ | |
| Lista de pedidos nuevos del domiciliario | `GET /api/trips/nearby` (por radio) | ⚠️ | Hoy el pedido se **lanza a todos los cercanos**. DOMISMIG pide pedidos **asignados** a un domiciliario. |
| Aviso en tiempo real de pedido nuevo | socket `trip:nearby` / `trip:assigned` + push | ✅ / por confirmar | La app actual escucha ambos. Falta confirmar cuál usa el flujo de domicilios. |
| Aceptar | `POST /api/drivers/pedidos/{id}/tomar` | ⚠️ | Es "el primero que lo toma se lo queda" (atómico). Sirve para aceptar, pero el modelo es de **tomar**, no de **asignado**. |
| Rechazar | `POST /api/trips/{id}/ignorar` (o `/decline`) | ✅ | "El conductor rechaza un viaje pendiente". Sin motivo. |
| Un pedido activo a la vez | `GET /api/trips/active` | ✅ | El backend ya trabaja con un viaje activo por conductor. |

## 4. Pedido en curso

| Paso en DOMISMIG | Ruta | Estado | Nota |
|---|---|---|---|
| Datos del pedido (recogida, entrega, contactos, coordenadas) | `GET /api/trips/{id}` | ✅ | Trae `origen`, `destino`, `receptorNombre`, `receptorTelefono`. Falta confirmar **nombre y teléfono de quien entrega** en la recogida. |
| **Valor que paga el domiciliario en la recogida** (`pagoRecogida`) | — | ❌ / por confirmar | No aparece en el modelo de viaje de la app. Puede existir en el cuerpo de `/api/admin/pedidos` (sin documentar). |
| Valor del domicilio | campo `precioEstimado` / `precioFinal` del viaje | ⚠️ | Existe un precio, pero no el **origen** (central / domiciliario / modificado) ni la autorización **`editable`** por pedido. |
| Modificar o ingresar el valor del domicilio | `POST /api/trips/{id}/complete` `{montoFinal}` | ⚠️ | Solo al cerrar. `PUT /api/trips/{id}/precio` es para que el **cliente** suba el precio mientras busca conductor: no sirve. Falta una ruta con la regla "solo si está autorizado". |
| Llegué a la recogida | `POST /api/trips/{id}/confirm-arrival` | ⚠️ | DOMISMIG no tiene este paso aparte; se puede llamar automáticamente al tocar "Ya recogí" si el backend lo exige. |
| Ya recogí | `POST /api/trips/{id}/start-trip` (pasa a `en_curso`) | ✅ | Existe también `POST …/pickup-photo` y `…/confirm-pickup` (sin documentar). |
| Ruta y tiempo estimado | `GET /api/trips/{id}/route` + socket `trip:eta_update` / `trip:route_update` | ✅ | |
| Ya llegué a la entrega | — | ❌ | No hay estado `llegada_entrega`. Puede manejarse solo en la app si el backend no lo necesita. |
| Foto de entrega (opcional) | `POST /api/trips/{id}/delivery-photo` | ✅ | |
| Confirmar entrega → **Entregado** | `POST /api/trips/{id}/complete` `{montoFinal?, pin?}` | ⚠️ | Hoy pasa a **`pendiente_confirmacion`** (espera al cliente) y cerca del destino **exige un PIN de 4 dígitos**. DOMISMIG pide quedar **Entregado** al confirmar, sin PIN. Hay que cambiarlo para los pedidos de la central. |
| Cancelación por la central | `POST /api/admin/pedidos/{id}/cancelar` + socket `trip:cancelled` | ✅ | |
| Cambios del pedido (dirección, valores) | `PATCH /api/admin/pedidos/{id}` | ✅ / por confirmar | Falta confirmar qué evento recibe el domiciliario. |

## 5. Historial, notificaciones, configuraciones y soporte

| Lo que necesita la app | Ruta | Estado | Nota |
|---|---|---|---|
| Historial paginado | `GET /api/trips/history` | ✅ | Hay que mapear los estados a "Entregado" / "Cancelado". |
| Detalle de un pedido del historial | `GET /api/trips/{id}` | ✅ | Línea de tiempo: confirmar si trae las horas de cada paso. |
| Notificaciones | `GET /api/notifications`, `PUT /api/notifications/read-all`, `PUT /api/notifications/{id}/read` | ✅ | Hay que mapear tipos a nuevo / cambio / alerta / sistema. |
| Preferencias | `GET/PUT /api/settings` | ✅ / por confirmar | El mapa preferido puede quedarse solo en el teléfono. |
| Ayuda y soporte | `GET /api/support/help`, tickets `/api/support/tickets` | ✅ | El contenido de la pantalla sigue pendiente de definir. |
| Mapa (teselas) | `GET /api/config/mapbox` | ✅ | Ya lo usa la app. |

## 6. Rutas que existen y DOMISMIG no usa (no se tocan)

Ofertas y contraofertas, reservas programadas, disputas, calificaciones, chat de viaje, SOS, referidos, grupo de
conductores, verificación de documentos, tarifa de ayuda, intermunicipal, **Mi cuota** (`/api/drivers/mi-cuota`),
empresas, moderación y administración. Siguen disponibles para el panel y la app del cliente.

## 7. Resumen

- **Se puede conectar ya** (sin cambios en el backend): inicio de sesión, perfil (ocultando la cédula en la app),
  conectado/desconectado, ubicación, aceptar (tomar), rechazar, pedido activo, "Ya recogí", foto de entrega,
  historial, detalle, notificaciones, soporte y mapa.
- **Necesita decisión o cambio en el backend:**
  1. Pedidos **asignados** por la central vs. **lanzados a todos** y tomados por el primero.
  2. Cierre **directo a Entregado y sin PIN** vs. `pendiente_confirmacion` + PIN actual.
  3. **Valor del domicilio** con origen y autorización `editable` por pedido, y ruta para modificarlo.
  4. **Pago en la recogida** (`pagoRecogida`) como campo del pedido.
  5. **Efectivo** del domiciliario (no existe).
  6. Recuperación de contraseña por **código** (actual) vs. **enlace** (diseño).
  7. Que el perfil **no envíe la cédula** a esta app.
