import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../../services/map_config.dart';
import '../tema.dart';

/// Ruta simulada "por calles" (en L) entre dos puntos.
/// ETAPA DE DISEÑO: en la etapa real la ruta viene del servicio de rutas
/// (`trip:route_update` / OpenRouteService), nunca inventada.
List<LatLng> rutaDemo(LatLng a, LatLng b) {
  final medio = (a.latitude + b.latitude) / 2;
  return [a, LatLng(medio, a.longitude), LatLng(medio, b.longitude), b];
}

/// Mapa real con la ubicación del domiciliario (punto azul), el destino
/// (pin verde = recogida, pin rojo = entrega) y la ruta en azul.
class MapaDomi extends StatefulWidget {
  final LatLng yo;
  final LatLng destino;
  final bool esRecogida;

  /// Espacio que tapan otros elementos (para encuadrar la ruta en lo visible).
  final EdgeInsets margen;

  const MapaDomi({
    super.key,
    required this.yo,
    required this.destino,
    required this.esRecogida,
    this.margen = const EdgeInsets.fromLTRB(48, 110, 48, 60),
  });

  @override
  State<MapaDomi> createState() => MapaDomiState();
}

class MapaDomiState extends State<MapaDomi> {
  final _controller = MapController();

  CameraFit get _encuadre => CameraFit.coordinates(
        coordinates: [widget.yo, widget.destino],
        padding: widget.margen,
        maxZoom: 17,
      );

  /// Centra de nuevo en la ruta completa (botón de ubicación).
  void recentrar() => _controller.fitCamera(_encuadre);

  @override
  Widget build(BuildContext context) {
    final ruta = rutaDemo(widget.yo, widget.destino);
    return FlutterMap(
      mapController: _controller,
      options: MapOptions(
        initialCameraFit: _encuadre,
        interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
      ),
      children: [
        TileLayer(urlTemplate: MapConfig.tileUrl, userAgentPackageName: 'co.centrallogisticagv.app'),
        PolylineLayer(polylines: [
          Polyline(
            points: ruta,
            strokeWidth: 6,
            color: ColoresDomi.azul,
            borderStrokeWidth: 3.5,
            borderColor: Colors.white,
            strokeJoin: StrokeJoin.round,
            strokeCap: StrokeCap.round,
          ),
        ]),
        MarkerLayer(markers: [
          Marker(
            point: widget.destino,
            width: 40,
            height: 52,
            alignment: Alignment.topCenter,
            child: PinDestino(esRecogida: widget.esRecogida),
          ),
          Marker(point: widget.yo, width: 56, height: 56, child: const PuntoYo()),
        ]),
        const AtribucionMapa(),
      ],
    );
  }
}

class AtribucionMapa extends StatelessWidget {
  const AtribucionMapa({super.key});

  @override
  Widget build(BuildContext context) => DefaultTextStyle.merge(
        style: const TextStyle(fontSize: 10),
        child: const SimpleAttributionWidget(source: Text('OpenStreetMap')),
      );
}

class PinDestino extends StatelessWidget {
  final bool esRecogida;
  const PinDestino({super.key, required this.esRecogida});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: esRecogida ? 'Punto de recogida' : 'Punto de entrega',
      child: CustomPaint(painter: _PinPainter(esRecogida)),
    );
  }
}

class _PinPainter extends CustomPainter {
  final bool recogida;
  _PinPainter(this.recogida);

  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 40, s.height / 52);
    final gota = Path()
      ..moveTo(20, 50)
      ..cubicTo(16, 42, 4, 34, 4, 21)
      ..arcToPoint(const Offset(36, 21), radius: const Radius.circular(16))
      ..cubicTo(36, 34, 24, 42, 20, 50)
      ..close();
    c.drawShadow(gota, Colors.black, 3, false);
    c.drawPath(gota, Paint()..color = recogida ? ColoresDomi.marca : ColoresDomi.rojo);
    c.drawPath(
      gota,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    if (recogida) {
      c.drawCircle(const Offset(20, 21), 6, Paint()..color = Colors.white);
    } else {
      c.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(20, 21), width: 12, height: 12), const Radius.circular(3)),
        Paint()..color = ColoresDomi.blanco,
      );
    }
  }

  @override
  bool shouldRepaint(_PinPainter o) => o.recogida != recogida;
}

/// Punto azul con halo que late (ubicación actual).
class PuntoYo extends StatefulWidget {
  const PuntoYo({super.key});
  @override
  State<PuntoYo> createState() => _PuntoYoState();
}

class _PuntoYoState extends State<PuntoYo> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Tu ubicación',
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) => Stack(alignment: Alignment.center, children: [
          Container(
            width: 24 + 30 * _c.value,
            height: 24 + 30 * _c.value,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: ColoresDomi.azul.withValues(alpha: 0.25 * (1 - _c.value)),
            ),
          ),
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: ColoresDomi.azul,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 4),
              boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 4)],
            ),
          ),
        ]),
      ),
    );
  }
}

/// Botón flotante redondo blanco (centrar ubicación, volver).
class BotonFlotante extends StatelessWidget {
  final IconData icono;
  final String descripcion;
  final VoidCallback onTap;
  const BotonFlotante({super.key, required this.icono, required this.descripcion, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      elevation: 4,
      shadowColor: const Color(0x4014161F),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Tooltip(
          message: descripcion,
          child: SizedBox(width: 48, height: 48, child: Icon(icono, color: ColoresDomi.tinta)),
        ),
      ),
    );
  }
}
