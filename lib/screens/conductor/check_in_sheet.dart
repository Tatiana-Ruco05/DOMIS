import 'package:flutter/material.dart';

import '../../services/api_client.dart';
import '../../services/api/http_client.dart' show ApiException;
import '../shared/ui_compartida.dart';

/// Motivos que acepta el servidor para responder a la alerta de quieto/desvío.
const motivosCheckIn = <String, String>{
  'trancon': 'Trancón',
  'descanso': 'Descanso',
  'falla': 'Falla mecánica',
  'necesito_ayuda': 'Necesito ayuda',
};

/// Hoja de "¿Todo bien?" del viaje intermunicipal. Un toque en el motivo lo
/// envía (`POST /api/trips/:id/check-in`); los errores (404/403/422/409)
/// muestran el mensaje del servidor sin cerrar la hoja.
Future<void> mostrarCheckIn(
  BuildContext context, {
  required String viajeId,
  String? titulo,
  String? mensaje,
  Future<void> Function(String viajeId, String motivo)? enviar,
}) {
  return mostrarHojaApp<void>(
    context,
    builder: (_) => _CheckInHoja(
      viajeId: viajeId,
      titulo: titulo,
      mensaje: mensaje,
      enviar: enviar ?? (id, m) => ApiClient.instance.checkInViaje(id, m),
    ),
  );
}

class _CheckInHoja extends StatefulWidget {
  final String viajeId;
  final String? titulo;
  final String? mensaje;
  final Future<void> Function(String viajeId, String motivo) enviar;

  const _CheckInHoja({required this.viajeId, required this.titulo, required this.mensaje, required this.enviar});

  @override
  State<_CheckInHoja> createState() => _CheckInHojaState();
}

class _CheckInHojaState extends State<_CheckInHoja> {
  String? _enviando;
  String? _error;

  Future<void> _elegir(String motivo) async {
    if (_enviando != null) return;
    setState(() {
      _enviando = motivo;
      _error = null;
    });
    try {
      await widget.enviar(widget.viajeId, motivo);
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) setState(() { _enviando = null; _error = e.message; });
    } catch (e) {
      if (mounted) setState(() { _enviando = null; _error = e.toString().replaceFirst('Exception: ', ''); });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TituloHoja(
          titulo: widget.titulo ?? '¿Todo bien en el pedido?',
          detalle: widget.mensaje ?? 'Cuéntanos qué pasa para avisarle a la central.',
        ),
        const SizedBox(height: 14),
        for (final e in motivosCheckIn.entries) ...[
          OpcionRadio(
            key: Key('check_in_${e.key}'),
            texto: e.value,
            elegida: _enviando == e.key,
            onTap: () => _elegir(e.key),
          ),
          const SizedBox(height: 8),
        ],
        if (_error != null) CajaAviso(texto: _error!, icono: Icons.error_outline_rounded),
      ],
    );
  }
}
