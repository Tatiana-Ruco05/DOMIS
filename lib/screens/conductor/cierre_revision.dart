import 'dart:async';
import 'package:flutter/material.dart';
import '../../contracts/trip_status.dart';
import '../../services/api/trip_service.dart';
import '../shared/ui_compartida.dart';

/// Aviso previo si el conductor cierra lejos del destino. true = seguir y justificar.
Future<bool> avisarCierreFueraDeDestino(BuildContext context) async {
  final r = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => DialogoApp(
      icono: Icons.wrong_location_outlined,
      colorIcono: ColoresApp.rojo,
      titulo: 'Estás lejos del destino',
      cuerpo: 'Si cierras aquí, el pedido queda en revisión: el cliente dirá si recibió su pedido y, si no, lo revisa un moderador. No se cancela ni se cierra solo.',
      textoPrincipal: 'Volver al pedido',
      onPrincipal: () => Navigator.pop(ctx, false),
      textoSecundario: 'Cerrar con justificación',
      onSecundario: () => Navigator.pop(ctx, true),
    ),
  );
  return r == true;
}

/// Pantalla "Cierre en revisión" del conductor: espera sin cerrar nada por tiempo.
class CierreEnRevisionConductorScreen extends StatefulWidget {
  final dynamic tripId;
  const CierreEnRevisionConductorScreen({super.key, required this.tripId});

  @override
  State<CierreEnRevisionConductorScreen> createState() => _CierreEnRevisionConductorScreenState();
}

class _CierreEnRevisionConductorScreenState extends State<CierreEnRevisionConductorScreen> {
  Timer? _timer;
  String _estado = TripStatus.cierreEnRevision;
  String? _respuesta;

  @override
  void initState() {
    super.initState();
    _leer();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => _leer());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _leer() async {
    try {
      final d = await TripService.getTripDetail(widget.tripId);
      if (!mounted) return;
      setState(() {
        _estado = (d['estado'] ?? _estado).toString();
        _respuesta = d['respuestaCliente']?.toString();
      });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final enRevision = _estado == TripStatus.cierreEnRevision;
    final titulo = enRevision
        ? 'Cierre en revisión'
        : _estado == TripStatus.finalizado
            ? 'Entrega confirmada'
            : 'Pedido en disputa';
    final texto = !enRevision
        ? (_estado == TripStatus.finalizado ? 'El pedido quedó finalizado.' : 'Un moderador está revisando el caso.')
        : _respuesta == 'no_recibi'
            ? 'El cliente indicó que no recibió el pedido. Un moderador revisará el caso.'
            : _respuesta == 'recibi'
                ? 'El cliente indicó que recibió el pedido. Un moderador cerrará el pedido.'
                : 'Estamos esperando la respuesta del cliente. No tienes que hacer nada más.';
    return Scaffold(
      appBar: AppBar(title: Text(titulo)),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(enRevision ? Icons.hourglass_top_rounded : Icons.check_circle_outline, size: 64, color: ColoresApp.azul),
          const SizedBox(height: 16),
          Text(texto, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16)),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst), child: const Text('Ir al inicio')),
          ),
        ]),
      ),
    );
  }
}
