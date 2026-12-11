import 'dart:convert';

import 'package:latlong2/latlong.dart';

import '../modelos.dart';

/// Progreso de la demo guardado en el dispositivo.
class ProgresoDemo {
  final Pedido? activo;
  final String? etapa;
  final DateTime? aceptadoEn;
  final DateTime? recogidoEn;
  final Efectivo efectivo;
  final List<PedidoHistorial> historial;
  final List<Movimiento> movimientos;

  const ProgresoDemo({
    required this.activo,
    required this.etapa,
    required this.aceptadoEn,
    required this.recogidoEn,
    required this.efectivo,
    required this.historial,
    required this.movimientos,
  });

  String codificar() => jsonEncode({
    'activo': activo == null ? null : _codificarPedido(activo!),
    'etapa': etapa,
    'aceptadoEn': aceptadoEn?.toIso8601String(),
    'recogidoEn': recogidoEn?.toIso8601String(),
    'efectivo': [
      efectivo.registrado,
      efectivo.pagosDesdeRegistro,
      efectivo.actualizado.toIso8601String(),
    ],
    'historial': [
      for (final pedido in historial)
        {
          'id': pedido.id,
          'estado': pedido.estado.name,
          'fecha': pedido.fecha.toIso8601String(),
          'recogidaNombre': pedido.recogidaNombre,
          'recogidaDireccion': pedido.recogidaDireccion,
          'entregaNombre': pedido.entregaNombre,
          'entregaDireccion': pedido.entregaDireccion,
          'pagoRecogida': pedido.pagoRecogida,
          'domicilio': pedido.domicilio,
          'fotoRuta': pedido.fotoRuta,
          'conFoto': pedido.conFoto,
          'motivo': pedido.motivo,
          'linea': [
            for (final evento in pedido.linea)
              [evento.evento, evento.en.toIso8601String()],
          ],
        },
    ],
    'movimientos': [
      for (final movimiento in movimientos)
        [
          movimiento.tipo.name,
          movimiento.concepto,
          movimiento.fecha.toIso8601String(),
          movimiento.valor,
          movimiento.pendiente,
        ],
    ],
  });

  factory ProgresoDemo.decodificar(String texto) {
    final datos = jsonDecode(texto) as Map<String, dynamic>;
    final efectivo = datos['efectivo'] as List<dynamic>;
    return ProgresoDemo(
      activo: datos['activo'] == null
          ? null
          : _leerPedido(datos['activo'] as Map<String, dynamic>),
      etapa: datos['etapa'] as String?,
      aceptadoEn: _fechaOpcional(datos['aceptadoEn']),
      recogidoEn: _fechaOpcional(datos['recogidoEn']),
      efectivo: Efectivo(
        registrado: efectivo[0] as int,
        pagosDesdeRegistro: efectivo[1] as int,
        actualizado: DateTime.parse(efectivo[2] as String),
      ),
      historial: (datos['historial'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(_leerHistorial)
          .toList(),
      movimientos: (datos['movimientos'] as List<dynamic>)
          .cast<List<dynamic>>()
          .map((movimiento) {
            return Movimiento(
              tipo: TipoMovimiento.values.byName(movimiento[0] as String),
              concepto: movimiento[1] as String,
              fecha: DateTime.parse(movimiento[2] as String),
              valor: movimiento[3] as int,
              pendiente: movimiento[4] as bool,
            );
          })
          .toList(),
    );
  }

  static DateTime? _fechaOpcional(Object? fecha) =>
      fecha == null ? null : DateTime.parse(fecha as String);

  static Map<String, Object?> _codificarLugar(Lugar lugar) => {
    'nombre': lugar.nombre,
    'contacto': lugar.contacto,
    'direccion': lugar.direccion,
    'referencia': lugar.referencia,
    'latitud': lugar.punto.latitude,
    'longitud': lugar.punto.longitude,
  };

  static Lugar _leerLugar(Map<String, dynamic> lugar) => Lugar(
    nombre: lugar['nombre'] as String,
    contacto: lugar['contacto'] as String,
    direccion: lugar['direccion'] as String,
    referencia: lugar['referencia'] as String,
    punto: LatLng(
      (lugar['latitud'] as num).toDouble(),
      (lugar['longitud'] as num).toDouble(),
    ),
  );

  static Map<String, Object?> _codificarPedido(Pedido pedido) => {
    'id': pedido.id,
    'asignadoEn': pedido.asignadoEn.toIso8601String(),
    'recogida': _codificarLugar(pedido.recogida),
    'entrega': _codificarLugar(pedido.entrega),
    'pagoRecogida': pedido.pagoRecogida,
    'valorOriginal': pedido.domicilio.valorOriginal,
    'valor': pedido.domicilio.valor,
    'origen': pedido.domicilio.origen?.name,
    'editable': pedido.domicilio.editable,
    'ruta': [
      pedido.ruta.recogidaKm,
      pedido.ruta.recogidaMin,
      pedido.ruta.entregaKm,
      pedido.ruta.entregaMin,
    ],
  };

  static Pedido _leerPedido(Map<String, dynamic> pedido) {
    final ruta = pedido['ruta'] as List<dynamic>;
    final origen = pedido['origen'] as String?;
    return Pedido(
      id: pedido['id'] as String,
      asignadoEn: DateTime.parse(pedido['asignadoEn'] as String),
      recogida: _leerLugar(pedido['recogida'] as Map<String, dynamic>),
      entrega: _leerLugar(pedido['entrega'] as Map<String, dynamic>),
      pagoRecogida: pedido['pagoRecogida'] as int,
      domicilio: ValorDomicilio(
        valor: pedido['valorOriginal'] as int?,
        origen: origen == null ? null : OrigenValor.values.byName(origen),
        editable: pedido['editable'] as bool,
      )..valor = pedido['valor'] as int?,
      ruta: Ruta(
        (ruta[0] as num).toDouble(),
        ruta[1] as int,
        (ruta[2] as num).toDouble(),
        ruta[3] as int,
      ),
    );
  }

  static PedidoHistorial _leerHistorial(Map<String, dynamic> pedido) =>
      PedidoHistorial(
        id: pedido['id'] as String,
        estado: EstadoFinal.values.byName(pedido['estado'] as String),
        fecha: DateTime.parse(pedido['fecha'] as String),
        recogidaNombre: pedido['recogidaNombre'] as String,
        recogidaDireccion: pedido['recogidaDireccion'] as String,
        entregaNombre: pedido['entregaNombre'] as String,
        entregaDireccion: pedido['entregaDireccion'] as String,
        pagoRecogida: pedido['pagoRecogida'] as int,
        domicilio: pedido['domicilio'] as int?,
        fotoRuta: pedido['fotoRuta'] as String?,
        conFoto: pedido['conFoto'] as bool,
        motivo: pedido['motivo'] as String?,
        linea: [
          for (final evento
              in (pedido['linea'] as List<dynamic>).cast<List<dynamic>>())
            EventoLinea(
              evento[0] as String,
              DateTime.parse(evento[1] as String),
            ),
        ],
      );
}
