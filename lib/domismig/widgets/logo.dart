import 'package:flutter/material.dart';

import '../marca.dart';
import '../tema.dart';

/// Isotipo: domiciliario en moto con un pin de ubicación (diseño Domismic).
class LogoDomi extends StatelessWidget {
  final double alto;

  /// true: en blanco (para fondos verdes).
  final bool claro;

  const LogoDomi({super.key, this.alto = 32, this.claro = false});

  @override
  Widget build(BuildContext context) {
    final color = claro ? ColoresDomi.blanco : ColoresDomi.marca;
    return SizedBox(
      width: alto * 1.25,
      height: alto,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned(left: 0, bottom: 0, child: Icon(Icons.delivery_dining, size: alto * 0.95, color: color)),
        Positioned(
          right: 0,
          top: -alto * 0.06,
          child: Icon(Icons.location_on, size: alto * 0.5, color: claro ? ColoresDomi.blanco : ColoresDomi.marca600),
        ),
      ]),
    );
  }
}

/// Nombre de la app en verde (o blanco sobre fondo verde).
class NombreMarca extends StatelessWidget {
  final double tamano;
  final bool claro;

  const NombreMarca({super.key, this.tamano = 20, this.claro = false});

  @override
  Widget build(BuildContext context) {
    return Text(
      Marca.nombre,
      style: TextStyle(
        fontSize: tamano,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.03 * tamano,
        height: 1,
        color: claro ? ColoresDomi.blanco : ColoresDomi.marca600,
      ),
    );
  }
}

/// Logo + nombre en una fila (encabezados).
class MarcaHorizontal extends StatelessWidget {
  final double tamano;
  final bool claro;
  const MarcaHorizontal({super.key, this.tamano = 20, this.claro = false});

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      LogoDomi(alto: tamano * 1.35, claro: claro),
      const SizedBox(width: 6),
      NombreMarca(tamano: tamano, claro: claro),
    ]);
  }
}

/// Ilustración decorativa: edificios en verde claro, colinas y el
/// domiciliario en moto con una caja de pedido.
class IlustracionCiudad extends StatelessWidget {
  final double alto;
  const IlustracionCiudad({super.key, this.alto = 150});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        height: alto,
        width: double.infinity,
        child: Stack(alignment: Alignment.bottomCenter, children: [
          const Positioned.fill(child: CustomPaint(painter: _CiudadPainter())),
          Positioned(
            bottom: alto * 0.1,
            child: Stack(clipBehavior: Clip.none, children: [
              Icon(Icons.delivery_dining, size: alto * 0.5, color: ColoresDomi.marca600),
              Positioned(
                left: alto * 0.02,
                top: alto * 0.04,
                child: Container(
                  width: alto * 0.16,
                  height: alto * 0.13,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF2B33D),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _CiudadPainter extends CustomPainter {
  const _CiudadPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final edificio = Paint()..color = const Color(0xFFD5EEDC);
    final ventana = Paint()..color = const Color(0xFFF1FAF3);
    const torres = [
      // x, ancho, alto (proporciones)
      (0.04, 0.09, 0.55), (0.14, 0.07, 0.72), (0.22, 0.1, 0.48), (0.34, 0.06, 0.62),
      (0.6, 0.08, 0.58), (0.7, 0.06, 0.78), (0.78, 0.1, 0.5), (0.9, 0.07, 0.66),
    ];
    for (final t in torres) {
      final r = Rect.fromLTWH(w * t.$1, h * (1 - t.$3), w * t.$2, h * t.$3);
      canvas.drawRRect(RRect.fromRectAndCorners(r, topLeft: const Radius.circular(3), topRight: const Radius.circular(3)), edificio);
      for (double y = r.top + 8; y < r.bottom - 14; y += 12) {
        for (double x = r.left + 5; x < r.right - 6; x += 9) {
          canvas.drawRect(Rect.fromLTWH(x, y, 4, 5), ventana);
        }
      }
    }
    final colina = Path()
      ..moveTo(0, h * 0.82)
      ..quadraticBezierTo(w * 0.25, h * 0.66, w * 0.5, h * 0.8)
      ..quadraticBezierTo(w * 0.75, h * 0.94, w, h * 0.74)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(colina, Paint()..color = const Color(0xFF8BD3A0));
    final suelo = Path()
      ..moveTo(0, h * 0.92)
      ..quadraticBezierTo(w * 0.5, h * 0.82, w, h * 0.92)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(suelo, Paint()..color = ColoresDomi.marca);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
