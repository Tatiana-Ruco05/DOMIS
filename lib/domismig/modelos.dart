import 'package:latlong2/latlong.dart';

/// Modelos de datos de DOMISMIG. Misma forma que el contrato con el backend
/// (`design/domigo/TRASPASO_BACKEND.md`, sección 5). Sin cédula en ningún lado.

class Lugar {
  final String nombre;
  final String contacto;
  final String direccion;
  final String referencia;
  final LatLng punto;
  const Lugar({
    required this.nombre,
    required this.contacto,
    required this.direccion,
    this.referencia = '',
    required this.punto,
  });
}

/// Origen del valor del domicilio.
enum OrigenValor { central, domiciliario, modificado }

class ValorDomicilio {
  int? valor;
  OrigenValor? origen;

  /// Autorización (decidida por la central, por pedido) para modificar el valor.
  final bool editable;

  /// Valor que fijó la central (para mostrarlo al modificar).
  final int? valorOriginal;

  ValorDomicilio({this.valor, this.origen, this.editable = false}) : valorOriginal = valor;

  String get textoOrigen => switch (origen) {
        OrigenValor.central => 'Fijado por la central',
        OrigenValor.modificado => 'Modificado por ti',
        OrigenValor.domiciliario => 'Registrado por ti',
        null => 'Lo registras en la entrega',
      };
}

class Ruta {
  final double recogidaKm;
  final int recogidaMin;
  final double entregaKm;
  final int entregaMin;
  const Ruta(this.recogidaKm, this.recogidaMin, this.entregaKm, this.entregaMin);
}

class Pedido {
  final String id;
  final DateTime asignadoEn;
  final Lugar recogida;
  final Lugar entrega;

  /// Lo que el domiciliario paga en la recogida (0 = no paga nada).
  final int pagoRecogida;
  final ValorDomicilio domicilio;
  final Ruta ruta;

  Pedido({
    required this.id,
    required this.asignadoEn,
    required this.recogida,
    required this.entrega,
    required this.pagoRecogida,
    required this.domicilio,
    required this.ruta,
  });
}

enum EstadoFinal { entregado, cancelado }

class EventoLinea {
  final String evento;
  final DateTime en;
  const EventoLinea(this.evento, this.en);
}

class PedidoHistorial {
  final String id;
  final EstadoFinal estado;
  final DateTime fecha;
  final String recogidaNombre;
  final String recogidaDireccion;
  final String entregaNombre;
  final String entregaDireccion;
  final int pagoRecogida;
  final int? domicilio;
  final String? fotoRuta; // ruta local de la foto (demo) o null
  final bool conFoto;
  final String? motivo;
  final List<EventoLinea> linea;

  const PedidoHistorial({
    required this.id,
    required this.estado,
    required this.fecha,
    required this.recogidaNombre,
    required this.recogidaDireccion,
    required this.entregaNombre,
    required this.entregaDireccion,
    required this.pagoRecogida,
    this.domicilio,
    this.fotoRuta,
    this.conFoto = false,
    this.motivo,
    required this.linea,
  });
}

enum TipoNotif { nuevo, cambio, alerta, sistema }

class Notificacion {
  final String id;
  final TipoNotif tipo;
  final String titulo;
  final String texto;
  final DateTime creadaEn;
  bool leida;
  Notificacion({
    required this.id,
    required this.tipo,
    required this.titulo,
    required this.texto,
    required this.creadaEn,
    this.leida = false,
  });
}

class Efectivo {
  int registrado;
  int pagosDesdeRegistro;
  DateTime actualizado;
  Efectivo({required this.registrado, required this.actualizado, this.pagosDesdeRegistro = 0});

  int get disponible => registrado - pagosDesdeRegistro;
}

enum MapaPreferido { google, waze }

class Preferencias {
  bool nuevos;
  bool cambios;
  bool alertas;
  bool sonido;
  MapaPreferido mapa;
  bool modoOscuro;
  Preferencias({
    this.nuevos = true,
    this.cambios = true,
    this.alertas = true,
    this.sonido = true,
    this.mapa = MapaPreferido.google,
    this.modoOscuro = false,
  });

  /// Interruptor general de Ajustes: encendido si hay algún aviso activo.
  bool get notificaciones => nuevos || cambios || alertas || sonido;
  set notificaciones(bool v) {
    nuevos = v;
    cambios = v;
    alertas = v;
    sonido = v;
  }
}

/// Movimiento de la billetera: ingreso (domicilio) o salida (pago).
enum TipoMovimiento { ingreso, pago }

class Movimiento {
  final TipoMovimiento tipo;
  final String concepto;
  final DateTime fecha;
  final int valor;

  /// true si la central aún no lo ha liquidado.
  final bool pendiente;
  const Movimiento({
    required this.tipo,
    required this.concepto,
    required this.fecha,
    required this.valor,
    this.pendiente = false,
  });
}

/// Mensaje del chat con la central.
class MensajeChat {
  final String texto;
  final DateTime en;

  /// true: lo escribió el domiciliario; false: la central.
  final bool mio;
  const MensajeChat({required this.texto, required this.en, required this.mio});
}
