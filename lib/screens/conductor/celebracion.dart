import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../shared/ui_compartida.dart' show ColoresApp, DialogoApp;

enum Celebracion { registro, aprobada }

/// Cuándo celebrar (lógica pura). Por usuario se recuerda si ya se celebró el
/// registro y el último estado de verificación visto en este celular:
/// - pendiente y registro aún no celebrado -> registro;
/// - aprobado y antes se vio pendiente/rechazado -> aprobada.
/// Un conductor ya aprobado que actualiza la app (sin estado previo) no celebra.
Celebracion? celebracionQueToca({
  required String? estado,
  required String? ultimoVisto,
  required bool registroVisto,
}) {
  if (estado == 'pendiente' && !registroVisto) return Celebracion.registro;
  if (estado == 'aprobado' && (ultimoVisto == 'pendiente' || ultimoVisto == 'rechazado')) {
    return Celebracion.aprobada;
  }
  return null;
}

/// Decide, deja las marcas en SharedPreferences y muestra la celebración.
/// Sin preferencias disponibles (p. ej. pruebas) no muestra nada.
Future<void> celebrarSiToca(BuildContext context, {required Object? userId, required String? estado, required String? nombre}) async {
  if (userId == null || estado == null) return;
  try {
    final prefs = await SharedPreferences.getInstance();
    final kRegistro = 'celebra_registro_$userId';
    final kEstado = 'celebra_estado_$userId';
    final cual = celebracionQueToca(
      estado: estado,
      ultimoVisto: prefs.getString(kEstado),
      registroVisto: prefs.getBool(kRegistro) == true,
    );
    await prefs.setString(kEstado, estado);
    if (cual == Celebracion.registro) await prefs.setBool(kRegistro, true);
    if (cual == null || !context.mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => DialogoCelebracion(cual: cual, nombre: nombre),
    );
  } catch (_) {
    // No bloquea el inicio.
  }
}

class DialogoCelebracion extends StatelessWidget {
  final Celebracion cual;
  final String? nombre;
  const DialogoCelebracion({super.key, required this.cual, this.nombre});

  @override
  Widget build(BuildContext context) {
    final primero = (nombre ?? '').trim().split(' ').first;
    final registro = cual == Celebracion.registro;
    return Stack(children: [
      DialogoApp(
        icono: Icons.celebration_rounded,
        colorIcono: registro ? ColoresApp.azul : ColoresApp.verde,
        titulo: registro
            ? (primero.isEmpty ? '¡Registro completo!' : '¡Registro completo, $primero!')
            : '¡Bienvenido a Central GV!',
        cuerpo: registro
            ? 'Estamos revisando tus documentos; te avisamos apenas tu cuenta esté aprobada.'
            : 'Tu cuenta está aprobada. Toca Conectarme para empezar a recibir servicios.',
        textoPrincipal: registro ? 'Entendido' : 'Empezar',
        onPrincipal: () => Navigator.of(context).pop(),
        desplazable: true,
      ),
      // Sin "reducir animaciones" del sistema solo se muestra el mensaje.
      if (!MediaQuery.disableAnimationsOf(context))
        const Positioned.fill(child: IgnorePointer(child: Confeti(key: Key('confeti')))),
    ]);
  }
}

/// ~80 piezas que caen durante [duracion]; sin dependencias.
class Confeti extends StatefulWidget {
  final Duration duracion;
  const Confeti({super.key, this.duracion = const Duration(seconds: 3)});

  @override
  State<Confeti> createState() => _ConfetiState();
}

class _ConfetiState extends State<Confeti> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duracion)..forward();
  late final List<_Pieza> _piezas = () {
    final r = math.Random(7);
    const colores = [ColoresApp.azul, ColoresApp.verde, ColoresApp.naranja, ColoresApp.rojo, Color(0xFFF5C400)];
    return List.generate(
        80,
        (_) => _Pieza(
              x: r.nextDouble(),
              retraso: r.nextDouble() * 0.45,
              fase: r.nextDouble() * 6.28,
              giro: (r.nextDouble() - 0.5) * 12,
              ancho: 6 + r.nextDouble() * 6,
              color: colores[r.nextInt(colores.length)],
            ));
  }();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) => CustomPaint(painter: _PintorConfeti(_piezas, _c.value)),
      );
}

class _Pieza {
  final double x, retraso, fase, giro, ancho;
  final Color color;
  const _Pieza({required this.x, required this.retraso, required this.fase, required this.giro, required this.ancho, required this.color});
}

class _PintorConfeti extends CustomPainter {
  final List<_Pieza> piezas;
  final double t;
  _PintorConfeti(this.piezas, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint();
    for (final z in piezas) {
      final avance = ((t - z.retraso) / (1 - z.retraso)).clamp(0.0, 1.0);
      if (avance <= 0 || avance >= 1) continue;
      final x = z.x * size.width + math.sin(avance * 6 + z.fase) * 18;
      final y = -20 + avance * (size.height + 40);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(avance * z.giro);
      p.color = z.color.withValues(alpha: avance > 0.85 ? (1 - avance) / 0.15 : 1);
      canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: z.ancho, height: z.ancho * 0.6), p);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_PintorConfeti old) => old.t != t;
}
