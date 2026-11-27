import 'package:flutter/material.dart';

import '../marca.dart';
import '../tema.dart';

/// Isotipo: pin de ubicación con líneas de velocidad y una flecha de avance.
/// Dibujado a mano (equivale al SVG `LogoMark` del prototipo, viewBox 56x48).
class LogoDomi extends StatelessWidget {
  final double alto;

  /// true: pin en tinta y flecha naranja (para fondos claros con acento).
  final bool tinta;

  const LogoDomi({super.key, this.alto = 32, this.tinta = false});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(alto * 56 / 48, alto),
      painter: _LogoPainter(
        pin: tinta ? ColoresDomi.tinta : ColoresDomi.naranja,
        flecha: tinta ? ColoresDomi.naranja : ColoresDomi.tinta,
      ),
    );
  }
}

class _LogoPainter extends CustomPainter {
  final Color pin;
  final Color flecha;
  _LogoPainter({required this.pin, required this.flecha});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 56, size.height / 48);

    final lineas = Paint()
      ..color = pin
      ..strokeWidth = 3.4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(const Offset(3, 16), const Offset(10, 16), lineas);
    canvas.drawLine(const Offset(1, 23.5), const Offset(10, 23.5), lineas);
    canvas.drawLine(const Offset(4, 31), const Offset(10, 31), lineas);

    final gota = Path()
      ..moveTo(34, 3)
      ..cubicTo(24.4, 3, 16.6, 10.6, 16.6, 20)
      ..cubicTo(16.6, 32.6, 34, 45, 34, 45)
      ..cubicTo(34, 45, 51.4, 32.6, 51.4, 20)
      ..cubicTo(51.4, 10.6, 43.6, 3, 34, 3)
      ..close();
    canvas.drawPath(gota, Paint()..color = pin);

    final chevron = Path()
      ..moveTo(30, 13.5)
      ..lineTo(38, 20.5)
      ..lineTo(30, 27.5);
    canvas.drawPath(
      chevron,
      Paint()
        ..color = flecha
        ..strokeWidth = 4.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_LogoPainter old) => old.pin != pin || old.flecha != flecha;
}

/// Nombre escrito en dos colores (ver [Marca]).
class NombreMarca extends StatelessWidget {
  final double tamano;

  /// Sobre fondo oscuro la primera parte va en blanco.
  final bool sobreOscuro;

  const NombreMarca({super.key, this.tamano = 20, this.sobreOscuro = false});

  @override
  Widget build(BuildContext context) {
    final base = TextStyle(
      fontSize: tamano,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.035 * tamano,
      height: 1,
    );
    return Text.rich(
      TextSpan(children: [
        TextSpan(
          text: Marca.nombreParte1,
          style: base.copyWith(color: sobreOscuro ? ColoresDomi.blanco : ColoresDomi.tinta),
        ),
        TextSpan(text: Marca.nombreParte2, style: base.copyWith(color: ColoresDomi.naranja)),
      ]),
      semanticsLabel: Marca.nombre,
    );
  }
}

/// Logo + nombre en una fila (encabezados).
class MarcaHorizontal extends StatelessWidget {
  final double tamano;
  final bool sobreOscuro;
  const MarcaHorizontal({super.key, this.tamano = 20, this.sobreOscuro = false});

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      LogoDomi(alto: tamano * 1.35),
      const SizedBox(width: 6),
      NombreMarca(tamano: tamano, sobreOscuro: sobreOscuro),
    ]);
  }
}
