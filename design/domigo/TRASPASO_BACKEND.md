# DOMIGO: traspaso para el equipo/agente del backend

> Documento para el Claude que trabaja en el **repositorio del backend** que hará funcionar la app DOMIGO.
> Reúne todo lo acordado hasta el 2026-11-27: requerimientos del dueño del producto, reglas de trabajo,
> diseño ya hecho, contratos de datos que la app espera y decisiones pendientes.
> **Si algo de este documento choca con el código existente del backend, manda el código**: avísalo
> y propón cómo conciliarlo antes de cambiar nada.

---

## 0. Reglas de trabajo (obligatorias)

1. **Nunca publicar artefactos** (páginas de claude.ai, lienzos de diseño, Claude Docs). La cuenta es prestada. Todo se entrega como **archivos locales** en el repositorio o en el equipo.
2. **No cambiar los requerimientos funcionales por iniciativa propia.** Si ves una mejora, **explica qué cambiarías y por qué, y espera aprobación** antes de modificar el alcance.
3. **No eliminar información** que el dueño pidió (campos, pantallas, estados).
4. **No inventar funcionalidades** sin consultar (por ejemplo, en Configuraciones solo va lo listado).
5. **Datos de prueba separados de producción.** Nada "quemado" como si fuera información real. Los seeds y mocks deben estar marcados como prueba.
6. **Nunca exponer números de cédula** en nada que reciba la app del domiciliario.
7. Commits y push **solo cuando el usuario lo pida**. Si se está en la rama principal, crear rama primero.
8. Comunicación con el usuario **en español**, clara y sin tecnicismos innecesarios.
9. Trabajar por etapas: **primero se aprobó el diseño (etapa 1, hecha)**. Ahora sigue hacer funcionar la app. No adelantar integraciones que no se hayan pedido.

---

## 1. Qué es DOMIGO

App móvil para **domiciliarios** (repartidores). Les permite:

- conectarse o desconectarse;
- recibir pedidos asignados por **la central**, aceptarlos o rechazarlos;
- ver direcciones y navegar a la recogida y a la entrega;
- registrar la información económica de cada servicio;
- confirmar la entrega con foto opcional;
- consultar historial y notificaciones.

- **Nombre:** DOMIGO. Eslogan: "Tu ruta, tu trabajo, tu tiempo".
- **"La central"** es quien crea y asigna los pedidos y fija valores. Hoy no tiene pantalla diseñada en esta etapa; puede ser el panel web o el panel de administración.
- **App existente:** el repo Flutter `github.com/Vectogv/CENTRALAPP` (paquete `central_logistica_gv`) es la app de CargaExpress con un **modo domicilios** (`lib/core/modo_domicilios.dart`, `kModoDomicilios = true`). DOMIGO es la evolución del lado del repartidor de esa app.
- **Stack conocido** (según `docs/PORTAFOLIO_DOMICILIOS.md` del repo de la app):

| Pieza | Stack | Despliegue |
|---|---|---|
| Backend | AdonisJS 6 + PostgreSQL + Redis + Socket.IO | Railway |
| Panel web | React 19 + Vite | Vercel |
| App | Flutter (flavors `cliente` y `conductor`) | Firebase FCM para push |
| Conexión | La app usa `Environment.apiBaseUrl = <base>/api`, socket en la misma URL | — |

---

## 2. Diseño ya aprobado como prototipo (etapa 1)

Está en el repo de la app: **`design/domigo/`**. Abrir `index.html` en el navegador.

- `js/data.js`: **forma exacta de los datos que la app espera** (la sección 5 la resume).
- `js/app.js`: reglas de UX y transiciones de estado del pedido.
- `README.md`: cómo usar el prototipo.

**Pantallas:** inicio de sesión, recuperación de contraseña, inicio, menú lateral, perfil, pedidos nuevos, pedido aceptado, recogida, navegación hacia recogida, entrega, navegación hacia entrega, confirmación de entrega con foto, entrega completada, historial, detalle de pedido histórico, notificaciones y configuraciones.

**Navegación inferior:** Inicio · Historial · Perfil. Con un pedido activo, **Inicio abre automáticamente la etapa en curso** (recogida o entrega).

**Menú lateral:** foto circular, nombre, "Domiciliario", interruptor conectado/desconectado. Opciones: **Historial de pedidos, Configuraciones, Cerrar sesión**. No hay una sección "Mis pedidos".

---

## 3. Requerimientos funcionales completos (del dueño del producto)

### 3.1 Inicio de sesión
- Correo, contraseña con mostrar/ocultar, botón iniciar sesión y enlace para recuperar contraseña.
- La recuperación envía un enlace al correo (el prototipo muestra "vence en 30 minutos"; ese tiempo es una sugerencia por confirmar).

### 3.2 Inicio
- **Encabezado:** menú, logo, campana con indicador de pendientes, foto y nombre del domiciliario.
- **Disponibilidad:** interruptor Conectado / Desconectado. Desconectado = no recibe nuevas asignaciones.
- **Efectivo:** dinero disponible, valor registrado por el domiciliario, botón para actualizarlo y fecha/hora de la última actualización.
- **Pedidos nuevos:** tarjetas con número de pedido, dirección de recogida, dirección de entrega, Aceptar y Rechazar. Se actualizan manualmente **y llegan automáticamente** cuando hay una nueva asignación.

### 3.3 Aceptar pedido
- Al aceptar: pantalla "¡Pedido aceptado!" con el texto "Dirígete al punto de recogida para continuar" y el botón Continuar, que lleva a la recogida.
- **Un pedido activo a la vez** (mientras no se definan entregas agrupadas).

### 3.4 Pedido activo: recogida
- Número del pedido, nombre del establecimiento o persona que entrega, teléfono de contacto, dirección de recogida y mapa con la ubicación actual y el punto de recogida.
- **Valor que el domiciliario paga en la recogida** y **valor del domicilio** (si está registrado), claramente diferenciados.
- Botones **Navegar** y **Ya recogí**.

### 3.5 Pedido activo: entrega
- Número del pedido, nombre de quien recibe, teléfono, dirección de entrega y mapa.
- **Valor del domicilio:**
  - si la central lo estableció, se muestra automáticamente;
  - el domiciliario lo puede **modificar solo si está autorizado**;
  - si no hay valor registrado, lo **ingresa manualmente**.
- Botones **Navegar** y **Ya llegué a la entrega**.

### 3.6 Finalización
- Confirmación de entrega con **foto opcional**: tomar, ver vista previa, volver a tomar u omitir. Luego **Confirmar entrega**.
- Al confirmar, el pedido pasa a **Entregado**, se muestra una animación y el pedido pasa al historial.

### 3.7 Mapas
- Ubicación actual, punto de recogida, punto de entrega, ruta, buscador manual de direcciones, botón de navegación y opción de abrir **Google Maps o Waze**.

### 3.8 Historial
- Por pedido: número, fecha y hora, destino, estado (**Entregado** o **Cancelado**) y valor del domicilio cuando exista. Incluye detalle de cada pedido.

### 3.9 Notificaciones
- Tipos: nuevos pedidos, cambios en pedidos, alertas de servicio.
- Visuales **y sonoras**. La campana muestra el número de pendientes.

### 3.10 Configuraciones (solo esto)
- Preferencias de notificaciones, mapa preferido (Google Maps o Waze), información de la app y ayuda y soporte.

### 3.11 Reglas de experiencia que el backend debe garantizar
| Regla | Qué debe hacer el servidor |
|---|---|
| Desconectado no recibe pedidos | No asignar ni enviar push/socket de pedidos nuevos a quien esté desconectado |
| Pedidos aceptados quedan asociados al domiciliario | La aceptación es **atómica**: si dos intentan aceptar, uno gana y el otro recibe 409 |
| Un pedido activo a la vez | Rechazar `aceptar` con 409 si ya tiene uno activo |
| No avanzar a entrega sin confirmar recogida | `recogido` solo desde `aceptado` |
| No finalizar sin confirmar entrega | `entregar` solo desde `llegada_entrega` |
| Diferenciar valores económicos | Campos separados: `pagoRecogida` y `domicilio.valor` |
| No mostrar cédula | Ningún payload hacia la app del domiciliario incluye cédula (de nadie) |
| Foto opcional | `entregar` acepta con o sin foto |

---

## 4. Ciclo de vida del pedido (vista del domiciliario)

```
 asignado ──aceptar──► aceptado ──recogido──► en_entrega ──llegue──► llegada_entrega ──entregar──► entregado
     │                    │                       │                        │
     └──rechazar──► (vuelve a la central)         └────────── cancelar (central) ─────────► cancelado
```

| Estado propuesto | Pantalla en la app | Posible equivalente actual en CargaExpress (`lib/contracts/trip_status.dart`) |
|---|---|---|
| `asignado` | Tarjeta en "Pedidos nuevos" | `pendiente` |
| `aceptado` | Pedido aceptado → Recogida | `aceptado` / `conductor_en_camino` |
| `en_entrega` | Entrega | `en_curso` |
| `llegada_entrega` | Confirmar entrega | `conductor_llegada` (hoy significa llegada a recogida, **ojo**) |
| `entregado` | Entrega completada / historial | `entregado` / `finalizado` |
| `cancelado` | Historial (Cancelado, con motivo) | `cancelado` |
| `rechazado` | No se muestra (vuelve a la central) | `rechazado` |

> **Decisión del backend:** reutilizar los estados existentes o crear los de domicilios. Revisa el código y
> `app/services/trip_status_labels.ts` y **propón la opción al usuario antes de implementarla**.

---

## 5. Contratos de datos que espera la app

Forma tomada de `design/domigo/js/data.js`. Los nombres pueden adaptarse a la convención del backend; si cambian, **documenta el mapeo**.

### 5.1 Domiciliario (`GET /me`)
```json
{ "id": "DOM-0142", "nombre": "Andrés Felipe Rojas", "rol": "Domiciliario",
  "correo": "...", "telefono": "300 555 0142", "fotoUrl": "https://... | null",
  "conectado": true }
```
Sin cédula.

### 5.2 Efectivo
```json
{ "registrado": 120000, "pagosRecogidaHoy": 46000, "disponible": 74000,
  "actualizado": "2026-11-27T07:42:00-05:00" }
```
- `registrado`: lo que el domiciliario declara con el botón "Actualizar".
- **Supuesto pendiente de confirmar:** `disponible = registrado − pagosRecogidaHoy` (suma de `pagoRecogida` de los pedidos recogidos desde la última actualización o del día).
- Valores en **pesos colombianos (COP) como enteros**, sin decimales.

### 5.3 Pedido
```json
{
  "id": "DMG-2418",
  "estado": "asignado",
  "asignadoEn": "2026-11-27T10:23:00-05:00",
  "recogida": { "nombre": "Panadería La Espiga", "contacto": "601 555 0187",
                "direccion": "Cra. 15 # 93-47, Chicó", "referencia": "Local 2",
                "lat": 4.676, "lng": -74.048 },
  "entrega":  { "nombre": "Laura Méndez", "contacto": "315 555 0123",
                "direccion": "Cl. 100 # 19-61, apto 502", "lat": 4.684, "lng": -74.045 },
  "pagoRecogida": 38500,
  "domicilio": { "valor": 7000, "origen": "central", "editable": true, "valorOriginal": 7000 },
  "ruta": { "recogidaKm": 2.4, "recogidaMin": 9, "entregaKm": 3.1, "entregaMin": 12 }
}
```
- `pagoRecogida` puede ser `0` ("No debes pagar nada").
- `domicilio.valor` puede ser `null` (sin valor registrado).
- `domicilio.origen` puede ser `"central"`, `"domiciliario"` (lo ingresó él) o `"modificado"` (cambió el de la central).
- `domicilio.editable` lo decide **la central por pedido**: es la autorización para modificar.
- Se necesitan `lat`/`lng` para el mapa y para abrir Google Maps o Waze. `ruta` es opcional; el ETA en vivo puede venir por socket, como hoy con `trip:eta_update`.

### 5.4 Historial (`GET /historial`) y detalle
```json
{ "id": "DMG-2412", "estado": "entregado | cancelado", "fecha": "ISO-8601",
  "recogida": { "nombre": "...", "direccion": "..." }, "entrega": { "nombre": "...", "direccion": "..." },
  "pagoRecogida": 24000, "domicilio": 7500, "fotoUrl": "https://... | null",
  "motivo": "solo si cancelado",
  "linea": [ { "evento": "aceptado", "en": "ISO" }, { "evento": "recogido", "en": "ISO" }, { "evento": "entregado", "en": "ISO" } ] }
```
Paginado y ordenado del más reciente al más antiguo. La app agrupa por día.

### 5.5 Notificación
```json
{ "id": "n1", "tipo": "nuevo | cambio | alerta | sistema", "titulo": "...", "texto": "...",
  "pedidoId": "DMG-2418 | null", "creadaEn": "ISO", "leida": false }
```

### 5.6 Preferencias (guardadas en el dispositivo o en el servidor; por decidir)
```json
{ "nuevos": true, "cambios": true, "alertas": true, "sonido": true, "mapa": "google | waze" }
```

---

## 6. API sugerida para la app del domiciliario

Sugerencia de partida, alineada con `docs/PORTAFOLIO_DOMICILIOS.md` §11 y con el prefijo `/api` que ya usa la app. **Revisa qué existe en el backend antes de crear nada** y reutiliza lo que sirva (auth, notificaciones, FCM, socket, evidencias).

| Método y ruta | Uso | Notas |
|---|---|---|
| `POST /api/auth/login` | Iniciar sesión | Ya existe (JWT + refresh) |
| `POST /api/auth/forgot-password` | Enviar enlace de recuperación | Responder igual exista o no el correo |
| `GET /api/domiciliario/me` | Perfil | Sin cédula |
| `PUT /api/domiciliario/disponibilidad` | `{ conectado: bool }` | Al desconectar deja de recibir asignaciones |
| `GET /api/domiciliario/efectivo` | Tarjeta de efectivo | |
| `PUT /api/domiciliario/efectivo` | `{ registrado: int }` | Guarda la fecha y hora; auditar |
| `GET /api/domiciliario/pedidos/nuevos` | Lista de asignados | Vacía si está desconectado |
| `POST /api/pedidos/:id/aceptar` | Aceptar | Atómico; 409 si ya tiene activo o si otro lo tomó |
| `POST /api/pedidos/:id/rechazar` | Rechazar | ¿Motivo? (por decidir); vuelve a la central |
| `GET /api/domiciliario/pedido-activo` | Reabrir la app en la etapa correcta | `null` si no hay |
| `POST /api/pedidos/:id/recogido` | "Ya recogí" | Solo desde `aceptado`; suma a `pagosRecogidaHoy` |
| `PUT /api/pedidos/:id/valor-domicilio` | `{ valor: int }` | 403 si `editable=false` y ya hay valor; guarda el original |
| `POST /api/pedidos/:id/llegada` | "Ya llegué a la entrega" | Solo desde `en_entrega` |
| `POST /api/pedidos/:id/entregar` | Confirmar entrega | multipart; `foto` opcional; solo desde `llegada_entrega` |
| `GET /api/domiciliario/historial?cursor=` | Historial | Entregados y cancelados |
| `GET /api/pedidos/:id` | Detalle | Solo pedidos del domiciliario |
| `GET /api/notificaciones` · `PUT /api/notificaciones/leer` | Campana | Contador de no leídas |

### Tiempo real (Socket.IO, sala del domiciliario) y push (FCM)
| Evento | Cuándo | La app hace |
|---|---|---|
| `pedido:asignado` | La central asigna (solo si está conectado) | Tarjeta nueva con brillo, banner, sonido y campana |
| `pedido:actualizado` | Cambia la dirección, los valores o `editable` | Refresca la pantalla y avisa (tipo `cambio`) |
| `pedido:cancelado` | La central cancela | Alerta (tipo `alerta`) y saca al domiciliario de la etapa activa |
| `notificacion:nueva` | Cualquier aviso | Incrementa la campana |
| `trip:eta_update` / `trip:route_update` | Ya existen | Se pueden reutilizar para ETA y ruta |

La push debe sonar con la app en segundo plano (en el repo de la app ya hay `firebase_messaging` y `flutter_local_notifications`).

---

## 7. Datos y persistencia sugeridos

- **Pedido:** campos de §5.3 más `domiciliario_id`, `central_id`/`negocio_id`, timestamps de cada evento y `evidencia_foto_url`.
- **`pedido_eventos`:** auditoría de cada transición (quién, cuándo, valor anterior y nuevo). Es importante para los cambios de `domicilio.valor`.
- **Efectivo:** registros con `registrado`, fecha y domiciliario; `pagosRecogidaHoy` calculado o acumulado.
- **Fotos:** almacenamiento de objetos (el portafolio sugiere Cloudinary o S3). Guardar la URL, no el binario.
- **Seeds de prueba:** usar los datos ficticios de `design/domigo/js/data.js`, marcados como prueba y nunca cargados en producción.

---

## 8. Identidad visual (por si el backend sirve correos o plantillas)

- **Colores:**

| Color | Hex | Uso |
|---|---|---|
| Naranja | `#FF6B1A` | Marca, acción principal, etapa de recogida |
| Tinta | `#14161F` | Superficies de marca, etapa de entrega |
| Blanco | `#FFFFFF` | Fondo |
| Gris claro | `#F4F5F7` | Fondos secundarios |
| Verde | `#15803D` | Confirmar, valor del domicilio |
| Azul | `#1D5BD8` | Navegación y mapas |
| Rojo | `#D92D20` | Rechazos y errores |

- **Tipografía:** Instrument Sans (ya incluida en `assets/fonts` de la app).
- **Logo:** pin de ubicación con líneas de velocidad y una flecha "GO". El SVG está en `design/domigo/js/components.js` (`LogoMark`).

---

## 9. Decisiones pendientes (preguntar al usuario, no asumir)

1. **Efectivo:** ¿`disponible = registrado − pagos en recogidas`? ¿Se reinicia a diario o en cada actualización?
2. **Estados:** ¿reutilizar los de CargaExpress o crear estados propios de domicilios? (§4)
3. **Rechazo:** ¿pide motivo? ¿Hay tiempo límite para aceptar antes de que el pedido vuelva a la central?
4. **Autorización para modificar el valor:** ¿por pedido (propuesto: `editable`), por domiciliario o por negocio?
5. **Quién es "la central":** ¿el panel web existente, un negocio o un despachador? ¿Uno o varios negocios?
6. **Ayuda y soporte:** contenido y canal (¿se reutilizan los tickets de soporte que ya existen?).
7. **Preferencias:** ¿solo en el dispositivo o también en el servidor?
8. **Nombre:** en el brief apareció una vez "DOMISMIG"; se usa **DOMIGO**. Confirmar.

## 10. Mejoras propuestas (no aprobadas; no implementar sin un sí)

- Deslizar para confirmar "Ya recogí" y "Ya llegué", para evitar toques accidentales en la moto.
- Que "Navegar" abra directamente la app de mapas preferida.
- Botón de llamar en la tarjeta del pedido nuevo.

---

## 11. Primer paso sugerido para el agente del backend

1. Leer el código del backend y compararlo con las secciones 4 a 6. Hacer una lista de **qué existe, qué se adapta y qué falta**.
2. Llevar esa lista y las decisiones de la sección 9 al usuario, **en español**, antes de escribir código.
3. Con su aprobación: implementar los endpoints y eventos por etapas (auth y perfil → disponibilidad y pedidos nuevos → ciclo del pedido → historial y notificaciones → efectivo), con pruebas.
