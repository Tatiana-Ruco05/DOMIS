// =============================================================================
// DOMISMIG · DATOS DE PRUEBA (DEMO)
// -----------------------------------------------------------------------------
// Todo lo de este archivo es información FICTICIA para revisar el diseño.
// NO es información de producción y no sale de ningún servidor.
// En la etapa de backend, cada bloque se reemplaza por la llamada real con la
// MISMA forma de datos (ver `design/domigo/TRASPASO_BACKEND.md`, sección 5).
// Nombres, teléfonos (555) y direcciones son inventados.
// =============================================================================

import 'package:latlong2/latlong.dart';

import '../modelos.dart';

/// true mientras la app use datos de prueba (etapa de diseño).
const bool kModoDemo = true;

/// GET /domiciliario/me (sin cédula).
class DomiciliarioDemo {
  static const String id = 'DOM-0142';
  static const String nombre = 'Andrés Felipe Rojas';
  static const String correo = 'andres.rojas@correo-prueba.co';
  static const String telefono = '300 555 0142';
  static const String direccion = 'Cra. 24 # 63-40, Galerías';
  static const String placa = 'XYZ 12F';
  static const String? fotoUrl = null; // null => ilustración por defecto
}

class DemoDatos {
  DemoDatos._();

  static DateTime _hoy(int h, int m) {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day, h, m);
  }

  static DateTime _ayer(int h, int m) => _hoy(h, m).subtract(const Duration(days: 1));

  /// Ubicación simulada del domiciliario (en la etapa real: GPS).
  static const LatLng miUbicacion = LatLng(4.6662, -74.0572);

  /// GET /domiciliario/efectivo
  static Efectivo efectivo() => Efectivo(registrado: 120000, pagosDesdeRegistro: 46000, actualizado: _hoy(7, 42));

  /// GET /domiciliario/pedidos/nuevos
  static List<Pedido> pedidosNuevos() {
    final ahora = DateTime.now();
    return [
      Pedido(
        id: 'DMG-2418',
        asignadoEn: ahora.subtract(const Duration(minutes: 1)),
        recogida: const Lugar(
          nombre: 'Panadería La Espiga',
          contacto: '601 555 0187',
          direccion: 'Cra. 15 # 93-47, Chicó',
          referencia: 'Local 2, junto a la farmacia',
          punto: LatLng(4.6767, -74.0485),
        ),
        entrega: const Lugar(
          nombre: 'Laura Méndez',
          contacto: '315 555 0123',
          direccion: 'Cl. 100 # 19-61, apto 502, Santa Bárbara',
          punto: LatLng(4.6862, -74.0525),
        ),
        pagoRecogida: 38500,
        domicilio: ValorDomicilio(valor: 7000, origen: OrigenValor.central, editable: true),
        ruta: const Ruta(2.4, 9, 3.1, 12),
      ),
      Pedido(
        id: 'DMG-2419',
        asignadoEn: ahora.subtract(const Duration(minutes: 3)),
        recogida: const Lugar(
          nombre: 'Droguería Vida Sana',
          contacto: '601 555 0144',
          direccion: 'Av. Cra. 19 # 120-08, Usaquén',
          punto: LatLng(4.6998, -74.0482),
        ),
        entrega: const Lugar(
          nombre: 'Camilo Torres',
          contacto: '320 555 0178',
          direccion: 'Cra. 11 # 118-35, casa 4, Santa Bibiana',
          punto: LatLng(4.6972, -74.0352),
        ),
        pagoRecogida: 52300,
        domicilio: ValorDomicilio(valor: 8000, origen: OrigenValor.central, editable: false),
        ruta: const Ruta(3.6, 14, 1.2, 6),
      ),
      Pedido(
        id: 'DMG-2421',
        asignadoEn: ahora.subtract(const Duration(minutes: 6)),
        recogida: const Lugar(
          nombre: 'Comidas Doña Rosa',
          contacto: '310 555 0109',
          direccion: 'Cl. 85 # 12-30, El Retiro',
          referencia: 'Ventanilla de domicilios',
          punto: LatLng(4.6679, -74.0531),
        ),
        entrega: const Lugar(
          nombre: 'Valentina Ríos',
          contacto: '301 555 0166',
          direccion: 'Cra. 9 # 80-15, oficina 301, Chicó',
          punto: LatLng(4.6638, -74.0498),
        ),
        pagoRecogida: 0,
        domicilio: ValorDomicilio(editable: true),
        ruta: const Ruta(1.8, 7, 0.9, 4),
      ),
    ];
  }

  static int _seq = 0;

  /// Simula el evento `pedido:asignado` (push / socket).
  static Pedido pedidoEntrante() {
    _seq++;
    return Pedido(
      id: 'DMG-${2423 + _seq}',
      asignadoEn: DateTime.now(),
      recogida: const Lugar(
        nombre: 'Ferretería El Tornillo',
        contacto: '601 555 0131',
        direccion: 'Cl. 72 # 20-14, Siete de Agosto',
        punto: LatLng(4.6597, -74.0681),
      ),
      entrega: const Lugar(
        nombre: 'Jorge Patiño',
        contacto: '312 555 0190',
        direccion: 'Cra. 24 # 63-40, Galerías',
        punto: LatLng(4.6478, -74.0731),
      ),
      pagoRecogida: 21000,
      domicilio: ValorDomicilio(valor: 6500, origen: OrigenValor.central, editable: true),
      ruta: const Ruta(2.0, 8, 2.7, 10),
    );
  }

  /// GET /domiciliario/historial
  static List<PedidoHistorial> historial() => [
        PedidoHistorial(
          id: 'DMG-2412',
          estado: EstadoFinal.entregado,
          fecha: _hoy(9, 31),
          recogidaNombre: 'Café Molienda',
          recogidaDireccion: 'Cl. 70 # 9-23, Quinta Camacho',
          entregaNombre: 'Sofía Gutiérrez',
          entregaDireccion: 'Cra. 7 # 72-41, Quinta Camacho',
          pagoRecogida: 24000,
          domicilio: 7500,
          conFoto: true,
          linea: [EventoLinea('Aceptado', _hoy(9, 2)), EventoLinea('Recogido', _hoy(9, 15)), EventoLinea('Entregado', _hoy(9, 31))],
        ),
        PedidoHistorial(
          id: 'DMG-2405',
          estado: EstadoFinal.cancelado,
          fecha: _hoy(8, 40),
          recogidaNombre: 'Frutería El Bosque',
          recogidaDireccion: 'Cl. 67 # 11-05, Chapinero',
          entregaNombre: 'Martín Quintero',
          entregaDireccion: 'Cl. 63 # 13-28, Chapinero',
          pagoRecogida: 0,
          motivo: 'Cancelado por la central: el cliente anuló la compra.',
          linea: [EventoLinea('Aceptado', _hoy(8, 31)), EventoLinea('Cancelado', _hoy(8, 40))],
        ),
        PedidoHistorial(
          id: 'DMG-2398',
          estado: EstadoFinal.entregado,
          fecha: _ayer(18, 12),
          recogidaNombre: 'Pizzería Forno 40',
          recogidaDireccion: 'Cl. 40 # 16-12, Teusaquillo',
          entregaNombre: 'Daniela Castro',
          entregaDireccion: 'Cra. 13 # 32-51, Teusaquillo',
          pagoRecogida: 45900,
          domicilio: 6000,
          linea: [EventoLinea('Aceptado', _ayer(17, 41)), EventoLinea('Recogido', _ayer(17, 58)), EventoLinea('Entregado', _ayer(18, 12))],
        ),
        PedidoHistorial(
          id: 'DMG-2390',
          estado: EstadoFinal.entregado,
          fecha: _ayer(16, 47),
          recogidaNombre: 'Papelería Punto Escolar',
          recogidaDireccion: 'Cl. 53 # 27-10, Galerías',
          entregaNombre: 'Oficina Grupo Andino',
          entregaDireccion: 'Av. Calle 26 # 69-76, torre 2',
          pagoRecogida: 18200,
          domicilio: 9000,
          conFoto: true,
          linea: [EventoLinea('Aceptado', _ayer(16, 5)), EventoLinea('Recogido', _ayer(16, 21)), EventoLinea('Entregado', _ayer(16, 47))],
        ),
        PedidoHistorial(
          id: 'DMG-2384',
          estado: EstadoFinal.entregado,
          fecha: _ayer(14, 5),
          recogidaNombre: 'Asadero Leña y Brasa',
          recogidaDireccion: 'Cra. 30 # 45-18, La Soledad',
          entregaNombre: 'Ricardo Peña',
          entregaDireccion: 'Cl. 45 # 22-07, apto 201, Palermo',
          pagoRecogida: 0,
          linea: [EventoLinea('Aceptado', _ayer(13, 38)), EventoLinea('Recogido', _ayer(13, 50)), EventoLinea('Entregado', _ayer(14, 5))],
        ),
      ];

  /// GET /notificaciones
  static List<Notificacion> notificaciones() {
    final ahora = DateTime.now();
    return [
      Notificacion(
          id: 'n1',
          tipo: TipoNotif.nuevo,
          titulo: 'Nuevo pedido asignado',
          texto: '#DMG-2418 · Recoge en Panadería La Espiga',
          creadaEn: ahora.subtract(const Duration(minutes: 1))),
      Notificacion(
          id: 'n2',
          tipo: TipoNotif.cambio,
          titulo: 'Pedido actualizado',
          texto: 'La central cambió la dirección de entrega de #DMG-2419.',
          creadaEn: ahora.subtract(const Duration(minutes: 6))),
      Notificacion(
          id: 'n3',
          tipo: TipoNotif.alerta,
          titulo: 'Pedido cancelado',
          texto: 'La central canceló #DMG-2405. Ya no debes recogerlo.',
          creadaEn: _hoy(8, 40)),
      Notificacion(
          id: 'n4',
          tipo: TipoNotif.sistema,
          titulo: 'Actualiza tu efectivo',
          texto: 'Tu último registro de efectivo fue a las 7:42 a. m.',
          creadaEn: _hoy(7, 50),
          leida: true),
      Notificacion(
          id: 'n5',
          tipo: TipoNotif.cambio,
          titulo: 'Valor del domicilio actualizado',
          texto: r'La central fijó $6.000 para #DMG-2398.',
          creadaEn: _ayer(17, 44),
          leida: true),
    ];
  }

  /// GET /domiciliario/billetera/movimientos
  static List<Movimiento> movimientos() => [
        Movimiento(tipo: TipoMovimiento.ingreso, concepto: 'Ingreso por domicilio #DMG-2412', fecha: _hoy(9, 31), valor: 7500),
        Movimiento(
            tipo: TipoMovimiento.pago, concepto: 'Pago pendiente a la central', fecha: _hoy(9, 15), valor: 3000, pendiente: true),
        Movimiento(tipo: TipoMovimiento.ingreso, concepto: 'Ingreso por domicilio #DMG-2398', fecha: _ayer(18, 12), valor: 6000),
        Movimiento(tipo: TipoMovimiento.ingreso, concepto: 'Ingreso por domicilio #DMG-2390', fecha: _ayer(16, 47), valor: 9000),
        Movimiento(tipo: TipoMovimiento.pago, concepto: 'Liquidación semanal a la central', fecha: _ayer(8, 0), valor: 12000),
      ];

  /// GET /domiciliario/chat (conversación con la central)
  static List<MensajeChat> chat() => [
        MensajeChat(texto: 'Hola, ¿en qué te podemos ayudar?', en: _hoy(7, 30), mio: false),
      ];

  /// Respuesta automática de prueba (en la etapa real responde una persona de la central).
  static const String respuestaChat = 'Recibimos tu mensaje. Una persona de la central te responde en breve. (Mensaje de prueba)';

  /// Teléfono de prueba de la central (Ayuda y soporte).
  static const String telefonoCentral = '601 555 0100';

  static const String versionApp = '1.0.0 (diseño)';
}
