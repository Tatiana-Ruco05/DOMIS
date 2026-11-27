# DOMIGO · Prototipo de diseño (etapa 1)

Prototipo navegable de la app móvil para domiciliarios. **Solo diseño visual y experiencia de usuario**: no hay backend ni integraciones reales. No modifica el código Flutter de la app.

## Cómo abrirlo

Abre `design/domigo/index.html` en Chrome o Edge (doble clic; no necesita servidor ni internet).

- **Prototipo navegable**: el teléfono funciona de verdad (aceptar, recoger, entregar, foto, menú, etc.). A la izquierda hay acceso directo a cada pantalla y estado. A la derecha están las notas de diseño y los controles para simular eventos de la central.
- **Todas las pantallas**: las 26 vistas lado a lado y el mapa de navegación entre ellas.
- **Sistema visual**: logo, colores, tipografía, componentes y animaciones.

Enlaces directos: `index.html#recogida`, `#entrega`, `#galeria`, `#sistema`…

## Estructura (pensada para conectar luego con el backend)

| Archivo | Contenido | En Flutter |
|---|---|---|
| `js/data.js` | **Datos de prueba** con la misma forma que devolvería la API | Modelos + repositorios |
| `js/components.js` | Componentes: tarjeta de pedido, valores, mapa, barra de etapas… | Widgets reutilizables |
| `js/screens.js` | Las pantallas, como funciones del estado | Screens |
| `js/app.js` | Estado, navegación y reglas de UX (sin recogida no hay entrega, etc.) | Providers / controladores |
| `css/domigo.css` | Variables de color, tipografía, radios y animaciones | `ThemeData` |
| `css/studio.css` | Solo el marco de presentación | — |

Tipografía: **Instrument Sans**, la misma que ya trae la app (`assets/fonts`).

## Reglas de UX aplicadas

- Desconectado: no se muestran ni llegan pedidos nuevos.
- Un pedido activo a la vez. Con pedido activo, "Inicio" abre la etapa en curso.
- Sin confirmar la recogida no se accede a la entrega. Sin "Ya llegué" no se confirma la entrega.
- "Pagas en la recogida" (naranja) y "Valor del domicilio" (verde) siempre separados.
- No se muestran números de cédula.
- La foto de evidencia es opcional.

## Pendiente de definir

- **Dinero disponible vs. valor registrado**: en el prototipo, disponible = registrado − pagos hechos en recogidas del día. Hay que confirmarlo.
- Contenido de **Ayuda y soporte**.
- Cuándo está "autorizado" el domiciliario a modificar el valor del domicilio: lo decide la central por pedido (`domicilio.editable`).
