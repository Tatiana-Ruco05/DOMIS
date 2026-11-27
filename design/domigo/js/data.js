/* =========================================================================
   DOMIGO · DATOS DE PRUEBA
   -------------------------------------------------------------------------
   Todo lo que hay en este archivo es información ficticia para visualizar
   el diseño. NO es información de producción.
   En la etapa de implementación, cada bloque se reemplaza por una llamada
   al backend con la MISMA forma de datos (ver comentarios de cada bloque).
   ========================================================================= */
window.MOCK = {

  /* GET /domiciliario/me */
  courier: {
    id: 'DOM-0142',
    nombre: 'Andrés Felipe Rojas',
    rol: 'Domiciliario',
    correo: 'andres.rojas@correo-prueba.co',
    telefono: '300 555 0142',
    fotoUrl: null // null => se muestra la ilustración de perfil por defecto
  },

  /* GET /domiciliario/efectivo
     disponible = registrado - pagosRecogidaHoy (supuesto por confirmar) */
  cash: {
    registrado: 120000,
    pagosRecogidaHoy: 46000,
    disponible: 74000,
    actualizado: 'Hoy, 7:42 a. m.'
  },

  /* GET /pedidos/nuevos
     domicilio.origen: 'central' | 'domiciliario' | null
     domicilio.editable: el domiciliario está autorizado a modificarlo */
  newOrders: [
    {
      id: 'DMG-2418', recibido: 'Hace 1 min',
      recogida: { nombre: 'Panadería La Espiga', contacto: '601 555 0187', direccion: 'Cra. 15 # 93-47, Chicó', referencia: 'Local 2, junto a la farmacia' },
      entrega:  { nombre: 'Laura Méndez', contacto: '315 555 0123', direccion: 'Cl. 100 # 19-61, apto 502, Santa Bárbara' },
      pagoRecogida: 38500,
      domicilio: { valor: 7000, origen: 'central', editable: true },
      ruta: { recogidaKm: 2.4, recogidaMin: 9, entregaKm: 3.1, entregaMin: 12 }
    },
    {
      id: 'DMG-2419', recibido: 'Hace 3 min',
      recogida: { nombre: 'Droguería Vida Sana', contacto: '601 555 0144', direccion: 'Av. Cra. 19 # 120-08, Usaquén', referencia: '' },
      entrega:  { nombre: 'Camilo Torres', contacto: '320 555 0178', direccion: 'Cra. 11 # 118-35, casa 4, Santa Bibiana' },
      pagoRecogida: 52300,
      domicilio: { valor: 8000, origen: 'central', editable: false },
      ruta: { recogidaKm: 3.6, recogidaMin: 14, entregaKm: 1.2, entregaMin: 6 }
    },
    {
      id: 'DMG-2421', recibido: 'Hace 6 min',
      recogida: { nombre: 'Comidas Doña Rosa', contacto: '310 555 0109', direccion: 'Cl. 85 # 12-30, El Retiro', referencia: 'Ventanilla de domicilios' },
      entrega:  { nombre: 'Valentina Ríos', contacto: '301 555 0166', direccion: 'Cra. 9 # 80-15, oficina 301, Chicó' },
      pagoRecogida: 0,
      domicilio: { valor: null, origen: null, editable: true },
      ruta: { recogidaKm: 1.8, recogidaMin: 7, entregaKm: 0.9, entregaMin: 4 }
    }
  ],

  /* Evento push/websocket: "pedido.asignado" (se usa para simular la llegada) */
  incoming: {
    id: 'DMG-2424', recibido: 'Ahora',
    recogida: { nombre: 'Ferretería El Tornillo', contacto: '601 555 0131', direccion: 'Cl. 72 # 20-14, Siete de Agosto', referencia: '' },
    entrega:  { nombre: 'Jorge Patiño', contacto: '312 555 0190', direccion: 'Cra. 24 # 63-40, Galerías' },
    pagoRecogida: 21000,
    domicilio: { valor: 6500, origen: 'central', editable: true },
    ruta: { recogidaKm: 2.0, recogidaMin: 8, entregaKm: 2.7, entregaMin: 10 }
  },

  /* GET /pedidos/historial */
  history: [
    {
      id: 'DMG-2412', grupo: 'Hoy · viernes 27 nov', fecha: '27 nov 2026', hora: '9:31 a. m.', estado: 'entregado',
      recogida: { nombre: 'Café Molienda', direccion: 'Cl. 70 # 9-23, Quinta Camacho' },
      entrega:  { nombre: 'Sofía Gutiérrez', direccion: 'Cra. 7 # 72-41, Quinta Camacho' },
      pagoRecogida: 24000, domicilio: 7500, foto: true,
      linea: [['Aceptado', '9:02 a. m.'], ['Recogido', '9:15 a. m.'], ['Entregado', '9:31 a. m.']]
    },
    {
      id: 'DMG-2405', grupo: 'Hoy · viernes 27 nov', fecha: '27 nov 2026', hora: '8:40 a. m.', estado: 'cancelado',
      recogida: { nombre: 'Frutería El Bosque', direccion: 'Cl. 67 # 11-05, Chapinero' },
      entrega:  { nombre: 'Martín Quintero', direccion: 'Cl. 63 # 13-28, Chapinero' },
      pagoRecogida: 0, domicilio: null, foto: false,
      motivo: 'Cancelado por la central: el cliente anuló la compra.',
      linea: [['Aceptado', '8:31 a. m.'], ['Cancelado', '8:40 a. m.']]
    },
    {
      id: 'DMG-2398', grupo: 'Ayer · jueves 26 nov', fecha: '26 nov 2026', hora: '6:12 p. m.', estado: 'entregado',
      recogida: { nombre: 'Pizzería Forno 40', direccion: 'Cl. 40 # 16-12, Teusaquillo' },
      entrega:  { nombre: 'Daniela Castro', direccion: 'Cra. 13 # 32-51, Teusaquillo' },
      pagoRecogida: 45900, domicilio: 6000, foto: false,
      linea: [['Aceptado', '5:41 p. m.'], ['Recogido', '5:58 p. m.'], ['Entregado', '6:12 p. m.']]
    },
    {
      id: 'DMG-2390', grupo: 'Ayer · jueves 26 nov', fecha: '26 nov 2026', hora: '4:47 p. m.', estado: 'entregado',
      recogida: { nombre: 'Papelería Punto Escolar', direccion: 'Cl. 53 # 27-10, Galerías' },
      entrega:  { nombre: 'Oficina Grupo Andino', direccion: 'Av. Calle 26 # 69-76, torre 2' },
      pagoRecogida: 18200, domicilio: 9000, foto: true,
      linea: [['Aceptado', '4:05 p. m.'], ['Recogido', '4:21 p. m.'], ['Entregado', '4:47 p. m.']]
    },
    {
      id: 'DMG-2384', grupo: 'Ayer · jueves 26 nov', fecha: '26 nov 2026', hora: '2:05 p. m.', estado: 'entregado',
      recogida: { nombre: 'Asadero Leña y Brasa', direccion: 'Cra. 30 # 45-18, La Soledad' },
      entrega:  { nombre: 'Ricardo Peña', direccion: 'Cl. 45 # 22-07, apto 201, Palermo' },
      pagoRecogida: 0, domicilio: null, foto: false,
      linea: [['Aceptado', '1:38 p. m.'], ['Recogido', '1:50 p. m.'], ['Entregado', '2:05 p. m.']]
    }
  ],

  /* GET /notificaciones   tipo: 'nuevo' | 'cambio' | 'alerta' | 'sistema' */
  notifications: [
    { id: 'n1', grupo: 'Hoy', tipo: 'nuevo',   titulo: 'Nuevo pedido asignado', texto: '#DMG-2418 · Recoge en Panadería La Espiga', hora: 'Hace 1 min', leida: false },
    { id: 'n2', grupo: 'Hoy', tipo: 'cambio',  titulo: 'Pedido actualizado', texto: 'La central cambió la dirección de entrega de #DMG-2419.', hora: 'Hace 6 min', leida: false },
    { id: 'n3', grupo: 'Hoy', tipo: 'alerta',  titulo: 'Pedido cancelado', texto: 'La central canceló #DMG-2405. Ya no debes recogerlo.', hora: '8:40 a. m.', leida: false },
    { id: 'n4', grupo: 'Hoy', tipo: 'sistema', titulo: 'Actualiza tu efectivo', texto: 'Tu último registro de efectivo fue a las 7:42 a. m.', hora: '7:50 a. m.', leida: true },
    { id: 'n5', grupo: 'Ayer', tipo: 'cambio', titulo: 'Valor del domicilio actualizado', texto: 'La central fijó $ 6.000 para #DMG-2398.', hora: '5:44 p. m.', leida: true }
  ],

  /* Preferencias locales del dispositivo */
  settings: {
    nuevos: true, cambios: true, alertas: true, sonido: true, mapa: 'google'
  },

  app: { version: '1.0.0 (diseño)' }
};
