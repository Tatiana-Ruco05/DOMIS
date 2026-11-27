import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/socket_service_client.dart';

/// Burbuja "escribiendo" con tres puntos que suben y bajan.
class PuntosEscribiendo extends StatefulWidget {
  final String? nombre;
  const PuntosEscribiendo({super.key, this.nombre});

  @override
  State<PuntosEscribiendo> createState() => _PuntosEscribiendoState();
}

class _PuntosEscribiendoState extends State<PuntosEscribiendo> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Widget _punto(int i) => AnimatedBuilder(
        animation: _ctrl,
        builder: (_, __) {
          final t = (_ctrl.value - i * 0.18) % 1.0;
          final dy = t < 0.5 ? -4.0 * (1 - (t - 0.25).abs() * 4).clamp(0.0, 1.0) : 0.0;
          return Transform.translate(
            offset: Offset(0, dy),
            child: Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: Colors.grey.shade500, shape: BoxShape.circle),
            ),
          );
        },
      );

  @override
  Widget build(BuildContext context) {
    final nombre = widget.nombre;
    return Padding(
      key: const Key('puntos_escribiendo'),
      padding: const EdgeInsets.only(bottom: 12),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(color: Colors.grey.shade200, borderRadius: BorderRadius.circular(16)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (nombre != null && nombre.isNotEmpty) ...[
              Text('$nombre está escribiendo', style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
              const SizedBox(width: 8),
            ],
            _punto(0),
            const SizedBox(width: 4),
            _punto(1),
            const SizedBox(width: 4),
            _punto(2),
          ]),
        ),
      ),
    );
  }
}

/// Emite y recibe "escribiendo" de una conversación o ticket.
/// `quien.value` es el nombre de quien escribe, o null. Se oculta con `false`,
/// con [ocultar] (llegó su mensaje) o tras 5 s sin señal.
class EscribiendoChat {
  final String tipo; // 'conversacion' | 'ticket'
  final int id;
  final ValueNotifier<String?> quien = ValueNotifier(null);
  StreamSubscription<Map<String, dynamic>>? _sub;
  Timer? _vence;
  Timer? _paraEmitir;
  DateTime _ultimoEmit = DateTime.fromMillisecondsSinceEpoch(0);
  bool _emitiendo = false;

  EscribiendoChat({required this.tipo, required this.id}) {
    _sub = SocketServiceClient.instance.onChatEscribiendo.listen((d) {
      if (d['tipo'] != tipo || int.tryParse('${d['id']}') != id) return;
      if (d['escribiendo'] == true) {
        quien.value = (d['nombre'] ?? 'Alguien').toString();
        _vence?.cancel();
        _vence = Timer(const Duration(seconds: 5), ocultar);
      } else {
        ocultar();
      }
    });
  }

  void ocultar() {
    _vence?.cancel();
    quien.value = null;
  }

  void _emit(bool v) => SocketServiceClient.instance
      .emit('chat:escribiendo', {'tipo': tipo, 'id': id, 'escribiendo': v});

  /// Llamar en cada cambio del campo de texto: máx. 1 emisión cada 2 s.
  void alEscribir() {
    final ahora = DateTime.now();
    if (!_emitiendo || ahora.difference(_ultimoEmit) >= const Duration(seconds: 2)) {
      _emitiendo = true;
      _ultimoEmit = ahora;
      _emit(true);
    }
    _paraEmitir?.cancel();
    _paraEmitir = Timer(const Duration(seconds: 3), alEnviar);
  }

  /// Al enviar el mensaje o tras 3 s sin teclear.
  void alEnviar() {
    _paraEmitir?.cancel();
    if (!_emitiendo) return;
    _emitiendo = false;
    _emit(false);
  }

  void dispose() {
    alEnviar();
    _vence?.cancel();
    _sub?.cancel();
    quien.dispose();
  }
}
