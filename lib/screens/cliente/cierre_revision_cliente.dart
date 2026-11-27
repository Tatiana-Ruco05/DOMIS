import 'package:flutter/material.dart';
import '../../services/api/trip_service.dart';
import '../shared/ui_compartida.dart';

/// El conductor cerró lejos del destino: el cliente dice si recibió o no su carga.
class CierreRevisionClienteScreen extends StatefulWidget {
  final dynamic tripId;
  final double? distanciaKm;
  final String? justificacion;
  const CierreRevisionClienteScreen({super.key, required this.tripId, this.distanciaKm, this.justificacion});

  @override
  State<CierreRevisionClienteScreen> createState() => _CierreRevisionClienteScreenState();
}

class _CierreRevisionClienteScreenState extends State<CierreRevisionClienteScreen> {
  bool _enviando = false;
  String? _error;
  String? _enviada;

  Future<void> _responder(String r) async {
    setState(() { _enviando = true; _error = null; });
    try {
      await TripService.cierreRespuesta(widget.tripId, r);
      if (mounted) setState(() => _enviada = r);
    } catch (_) {
      if (mounted) setState(() => _error = 'No pudimos enviar tu respuesta. Intenta de nuevo.');
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final km = widget.distanciaKm;
    return Scaffold(
      appBar: AppBar(title: const Text('Cierre en revisión')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Icon(Icons.fact_check_outlined, size: 56, color: ColoresApp.azul),
          const SizedBox(height: 16),
          Text(
            km == null
                ? 'El conductor cerró el viaje lejos del destino.'
                : 'El conductor cerró el viaje a ${km.toStringAsFixed(1)} km del destino.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
          if ((widget.justificacion ?? '').isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('Dijo: "${widget.justificacion}"', textAlign: TextAlign.center),
          ],
          const SizedBox(height: 24),
          if (_enviada != null)
            Text(
              _enviada == 'recibi'
                  ? 'Gracias. Un moderador cerrará el viaje.'
                  : 'Gracias. Un moderador revisará el caso contigo.',
              textAlign: TextAlign.center,
            )
          else ...[
            const Text('¿Recibiste tu carga?', textAlign: TextAlign.center),
            const SizedBox(height: 12),
            ElevatedButton(onPressed: _enviando ? null : () => _responder('recibi'), child: const Text('Sí, la recibí')),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: _enviando ? null : () => _responder('no_recibi'), child: const Text('No la recibí')),
          ],
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: ColoresApp.rojo))),
          const Spacer(),
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cerrar')),
        ]),
      ),
    );
  }
}
