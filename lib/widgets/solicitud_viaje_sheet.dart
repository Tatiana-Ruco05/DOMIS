import 'dart:async';

import 'package:flutter/material.dart';

import '../contracts/ayuda.dart' show montoAyudaDe, pisosAyuda, requiereAyudaDe;
import '../contracts/solicitud.dart' show solicitudSigueAbierta;
import '../core/direccion_corta.dart';
import '../core/formato_dinero.dart';
import '../screens/conductor/solicitudes_disponibles_section.dart' show SolicitudDisponibleCard;
import '../screens/shared/ui_compartida.dart';
import '../services/api/trip_service.dart';
import 'vehiculo_mapa.dart' show tipoVehiculoMapaDe;

export '../contracts/solicitud.dart' show solicitudSigueAbierta;

/// Hoja "Nueva solicitud" del conductor: precio, ayuda, ruta corta, chips y
/// una cuenta atrás de 60 s. Si el conductor la toca deja de cerrarse sola
/// (solo se cierra si la solicitud deja de estar abierta). Completa los datos
/// con GET /api/trips/:id.
class SolicitudViajeSheet extends StatefulWidget {
  final String tripId;
  final Map<String, dynamic> resumen; // payload de trip:nearby o del polling
  final double? conductorLat;
  final double? conductorLng;
  final VoidCallback onVer;
  final Duration duracion;
  final String? etiqueta; // p. ej. "Subió a $X" cuando el cliente subió el precio

  const SolicitudViajeSheet({
    super.key,
    required this.tripId,
    required this.resumen,
    required this.onVer,
    this.conductorLat,
    this.conductorLng,
    this.duracion = const Duration(seconds: 60),
    this.etiqueta,
  });

  @override
  State<SolicitudViajeSheet> createState() => _SolicitudViajeSheetState();
}

class _SolicitudViajeSheetState extends State<SolicitudViajeSheet> {
  Map<String, dynamic>? _detalle;
  late int _restante;
  Timer? _timer;
  bool _tocada = false;

  @override
  void initState() {
    super.initState();
    _restante = widget.duracion.inSeconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_restante <= 1) {
        t.cancel();
        if (!_tocada) Navigator.of(context).maybePop();
        return;
      }
      setState(() => _restante--);
      // Cada 5 s se confirma que la solicitud sigue abierta: si ya la tomó
      // alguien (incluido este conductor) o se canceló, el aviso se cierra.
      if (_restante % 5 == 0) _cargarDetalle();
    });
    _cargarDetalle();
  }

  void _cargarDetalle() {
    TripService.getTripDetail(widget.tripId).then((d) {
      if (!mounted) return;
      if (!solicitudSigueAbierta(d['estado'])) {
        _timer?.cancel();
        Navigator.of(context).maybePop();
        return;
      }
      setState(() => _detalle = d);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Map<String, dynamic> get _datos => {...widget.resumen, ...?_detalle};

  String _direccion(dynamic v) {
    if (v is String) return v;
    if (v is Map) return (v['direccion'] as String?) ?? '';
    return '';
  }

  num? _num(dynamic v) => v == null ? null : num.tryParse(v.toString());

  void _ignorar() {
    TripService.ignorar(widget.tripId).catchError((_) {});
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final v = _datos;
    final precio = _num(v['precioEstimado']) ?? _num(v['precioCliente']);
    final ayuda = montoAyudaDe(v);
    final origen = _direccion(v['origen']);
    final destino = _direccion(v['destino']);
    final carga = (v['descripcion'] ?? v['carga'])?.toString().trim() ?? '';
    final kmRecogida = SolicitudDisponibleCard.kmHastaRecogida(v, widget.conductorLat, widget.conductorLng);
    final kmRuta = SolicitudDisponibleCard.kmRuta(v);
    final vehiculo = v['tipoVehiculoRequerido']?.toString().trim();
    final piso = requiereAyudaDe(v) ? pisosAyuda[_num(v['pisoOrigen'])?.toInt()] : null;
    final total = widget.duracion.inSeconds;
    String fmtKm(double km) => SolicitudDisponibleCard.formatoKm(km).replaceAll('.', ',');

    return Listener(
      onPointerDown: (_) => _tocada = true,
      child: HojaApp(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              const ChipEstado.verde('Nueva solicitud', icono: Icons.bolt_rounded),
              const Spacer(),
              ChipEstado.azul('Quedan $_restante s', icono: Icons.timer_outlined),
            ]),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: total == 0 ? 0 : _restante / total,
                minHeight: 4,
                backgroundColor: ColoresApp.divisor,
                color: ColoresApp.azul,
              ),
            ),
            const SizedBox(height: 16),
            Text(widget.etiqueta ?? 'El cliente ofrece', style: TextStyle(fontSize: 13, color: ColoresApp.textoSecundario)),
            const SizedBox(height: 2),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(formatearPesos(precio, siNulo: '—'),
                        style: const TextStyle(
                            fontSize: 34, fontWeight: FontWeight.w800, color: ColoresApp.textoOscuro, letterSpacing: -0.5)),
                  ),
                ),
                if (ayuda > 0) ...[
                  const SizedBox(width: 10),
                  ChipEstado.verde('+ Ayuda ${formatearPesos(ayuda)}'),
                ],
              ],
            ),
            const SizedBox(height: 16),
            _parada(
              ColoresApp.verde,
              kmRecogida == null ? 'Recoge' : 'Recoge · a ${fmtKm(kmRecogida)} de ti',
              origen.isEmpty ? 'Cerca de ti' : origen,
            ),
            const SizedBox(height: 12),
            _parada(
              ColoresApp.rojo,
              kmRuta == null ? 'Entrega' : 'Entrega · pedido de ${fmtKm(kmRuta)}',
              destino.isEmpty ? 'Cargando…' : destino,
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (vehiculo != null && vehiculo.isNotEmpty)
                  _chipGris(Icons.local_shipping_outlined, tipoVehiculoMapaDe(vehiculo).nombre),
                if (piso != null) _chipGris(Icons.front_hand_outlined, 'Ayuda · $piso'),
                if (carga.isNotEmpty) _chipGris(Icons.inventory_2_outlined, carga),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _ignorar,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      side: const BorderSide(color: ColoresApp.borde),
                      foregroundColor: ColoresApp.gris,
                    ),
                    child: const Text('Ignorar', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onVer();
                    },
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      backgroundColor: ColoresApp.azul,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: const Text('Ver y ofertar', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _chipGris(IconData icono, String texto) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: ColoresApp.fondo, borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icono, size: 14, color: ColoresApp.textoSecundario),
          const SizedBox(width: 5),
          Flexible(
            child: Text(texto,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: ColoresApp.textoOscuro)),
          ),
        ]),
      );

  Widget _parada(Color color, String titulo, String dir) {
    final cb = calleYBarrio(dir);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(titulo, style: const TextStyle(fontSize: 12, color: ColoresApp.textoSecundario)),
            Text(cb.calle,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: ColoresApp.textoOscuro),
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
            if (cb.barrio.isNotEmpty)
              Text(cb.barrio,
                  style: const TextStyle(fontSize: 13, color: ColoresApp.textoSecundario),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
          ]),
        ),
      ],
    );
  }
}
