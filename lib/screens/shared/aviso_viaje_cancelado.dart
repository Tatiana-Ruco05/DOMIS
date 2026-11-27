import 'package:flutter/material.dart';
import '../../contracts/cancelacion.dart';
import '../../core/navegador_global.dart';
import 'ui_compartida.dart' show DialogoApp, ColoresApp;

/// Texto del diálogo cuando un viaje termina sin que el usuario lo haya hecho.
class AvisoViajeCancelado {
  final String titulo;
  final String? cuerpo;
  const AvisoViajeCancelado(this.titulo, this.cuerpo);
}

/// Qué decir según quién canceló (`canceladoPor`: cliente | conductor | admin
/// | sistema; null = el servidor no lo dijo). Null = no mostrar: canceló el
/// propio usuario ([miRol]) o fue el sistema (el rastreo del cliente ya tiene
/// su aviso honesto "No encontramos conductor" con las acciones para reintentar).
AvisoViajeCancelado? avisoViajeCancelado({
  required String? canceladoPor,
  required String? miRol,
  String? motivo,
  bool reabierta = false,
}) {
  if (canceladoPor != null && canceladoPor == miRol) return null;
  if (esCanceladoPorSistema(canceladoPor: canceladoPor, motivo: motivo)) return null;
  final m = motivo?.trim();
  final partes = [
    if (m != null && m.isNotEmpty) 'Motivo: $m',
    if (reabierta) 'Estamos buscando otro repartidor.',
  ];
  final cuerpo = partes.isEmpty ? null : partes.join('\n');
  switch (canceladoPor) {
    case 'cliente':
      return AvisoViajeCancelado('El cliente canceló el pedido', cuerpo);
    case 'conductor':
      return AvisoViajeCancelado('El repartidor canceló el pedido', cuerpo);
    case 'admin':
      return AvisoViajeCancelado('Soporte canceló el pedido', cuerpo);
    default:
      return AvisoViajeCancelado('El pedido fue cancelado', cuerpo);
  }
}

final Set<String> _avisados = {};

/// Solo para pruebas: olvida los viajes ya avisados.
@visibleForTesting
void reiniciarAvisosViaje() => _avisados.clear();

/// Marca un viaje como ya avisado (o como cancelado por el propio usuario)
/// para que el socket, el sondeo o el push no lo repitan.
void marcarViajeAvisado(Object? viajeId, [String estado = 'cancelado']) {
  if (viajeId != null) _avisados.add('$viajeId:$estado');
}

/// Punto único: diálogo "el viaje fue cancelado" con un solo botón que lleva
/// al inicio. Una sola vez por viaje, venga por socket, sondeo o al reanudar.
/// Devuelve true si el aviso está (o ya estuvo) en pantalla: quien llama NO
/// debe sacar al usuario de la pantalla, el botón lo hace.
bool avisarViajeCancelado({
  required Object? viajeId,
  required String? miRol,
  String? canceladoPor,
  String? motivo,
  bool reabierta = false,
}) {
  final id = viajeId?.toString();
  if (id == null) return false;
  if (_avisados.contains('$id:cancelado')) return true;
  final aviso = avisoViajeCancelado(
      canceladoPor: canceladoPor, miRol: miRol, motivo: motivo, reabierta: reabierta);
  if (aviso == null) return false;
  final ctx = navegadorGlobal.currentContext;
  if (ctx == null) return false;
  _avisados.add('$id:cancelado');
  showDialog<void>(
    context: ctx,
    barrierDismissible: false,
    builder: (d) => PopScope(
      canPop: false,
      child: DialogoApp(
        icono: Icons.cancel_outlined,
        colorIcono: ColoresApp.rojo,
        titulo: aviso.titulo,
        cuerpo: aviso.cuerpo ?? 'Te llevamos al inicio.',
        textoPrincipal: 'Entendido',
        onPrincipal: () {
          Navigator.of(d).pop();
          navegadorGlobal.currentState?.popUntil((r) => r.isFirst);
        },
      ),
    ),
  );
  return true;
}

/// El viaje pasó a disputa mientras el usuario estaba en otra pantalla.
/// Mismo patrón: una vez por viaje, botón único al inicio.
bool avisarViajeEnDisputa({required Object? viajeId}) {
  final id = viajeId?.toString();
  if (id == null) return false;
  if (_avisados.contains('$id:disputa')) return true;
  final ctx = navegadorGlobal.currentContext;
  if (ctx == null) return false;
  _avisados.add('$id:disputa');
  showDialog<void>(
    context: ctx,
    barrierDismissible: false,
    builder: (d) => PopScope(
      canPop: false,
      child: DialogoApp(
        icono: Icons.gavel_outlined,
        colorIcono: ColoresApp.rojo,
        titulo: 'El pedido está en disputa',
        cuerpo: 'Un moderador lo revisará y te avisaremos del resultado.',
        textoPrincipal: 'Entendido',
        onPrincipal: () {
          Navigator.of(d).pop();
          navegadorGlobal.currentState?.popUntil((r) => r.isFirst);
        },
      ),
    ),
  );
  return true;
}
