import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import '../../services/map_config.dart';
import '../demo/datos_demo.dart';
import '../estado.dart';
import '../modelos.dart';
import '../tema.dart';
import '../widgets/comunes.dart';
import '../widgets/mapa_domi.dart';
import 'navegacion_screen.dart';

/// Pestaña Mapa: tu ubicación, los puntos de recogida de los domicilios
/// disponibles (o el destino del pedido activo con su ruta) y un buscador
/// de direcciones.
///
/// ETAPA DE DISEÑO: el buscador solo encuentra las direcciones de los
/// pedidos de prueba. En la etapa real usa el servicio de geocodificación.
class MapaScreen extends StatefulWidget {
  const MapaScreen({super.key});

  @override
  State<MapaScreen> createState() => _MapaScreenState();
}

/// Un punto que se puede buscar y marcar en el mapa.
class _Sitio {
  final Lugar lugar;
  final bool recogida;
  final String pedidoId;
  const _Sitio(this.lugar, this.recogida, this.pedidoId);
}

class _MapaScreenState extends State<MapaScreen> {
  final _e = EstadoDomi.i;
  final _mapa = MapController();
  final _buscar = TextEditingController();
  final _foco = FocusNode();
  _Sitio? _elegido;

  @override
  void initState() {
    super.initState();
    _foco.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _buscar.dispose();
    _foco.dispose();
    super.dispose();
  }

  /// Sitios visibles: el destino del pedido activo o las recogidas disponibles.
  List<_Sitio> get _sitios {
    final p = _e.activo;
    if (p != null) {
      final recogida = _e.etapa != Etapa.entrega && _e.etapa != Etapa.llegada;
      return [_Sitio(recogida ? p.recogida : p.entrega, recogida, p.id)];
    }
    if (!_e.conectado) return const [];
    return [for (final x in _e.pedidos) _Sitio(x.recogida, true, x.id)];
  }

  /// Todo lo que se puede buscar (recogidas y entregas conocidas).
  List<_Sitio> get _buscables {
    final todos = <_Sitio>[];
    final p = _e.activo;
    if (p != null) todos.addAll([_Sitio(p.recogida, true, p.id), _Sitio(p.entrega, false, p.id)]);
    if (_e.conectado) {
      for (final x in _e.pedidos) {
        todos.addAll([_Sitio(x.recogida, true, x.id), _Sitio(x.entrega, false, x.id)]);
      }
    }
    return todos;
  }

  _Sitio? get _elegidoVisible {
    final sitio = _elegido;
    if (sitio == null) return null;
    return _buscables.any((disponible) => disponible.pedidoId == sitio.pedidoId) ? sitio : null;
  }

  List<_Sitio> _resultados(String q) {
    final t = q.trim().toLowerCase();
    if (t.isEmpty) return const [];
    return _buscables
        .where((s) => s.lugar.direccion.toLowerCase().contains(t) || s.lugar.nombre.toLowerCase().contains(t))
        .take(5)
        .toList();
  }

  void _elegir(_Sitio s) {
    _foco.unfocus();
    _buscar.text = s.lugar.direccion;
    setState(() => _elegido = s);
    _mapa.move(s.lugar.punto, 16);
  }

  void _centrar() {
    final puntos = [DemoDatos.miUbicacion, for (final s in _sitios) s.lugar.punto];
    if (puntos.length == 1) {
      _mapa.move(puntos.first, 15);
    } else {
      _mapa.fitCamera(CameraFit.coordinates(coordinates: puntos, padding: const EdgeInsets.fromLTRB(48, 120, 48, 160), maxZoom: 16));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: barraDomi(context, 'Mapa', alVolver: () => _e.pestana.value = 0),
      body: ListenableBuilder(
        listenable: _e,
        builder: (context, _) {
          final sitios = _sitios;
          final activo = _e.activo;
          final elegido = _elegidoVisible;
          final resultados = _foco.hasFocus ? _resultados(_buscar.text) : const <_Sitio>[];
          return Stack(children: [
            Positioned.fill(
              child: FlutterMap(
                mapController: _mapa,
                options: MapOptions(
                  initialCenter: DemoDatos.miUbicacion,
                  initialZoom: 14,
                  interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
                  onTap: (_, __) => setState(() => _elegido = null),
                ),
                children: [
                  TileLayer(urlTemplate: MapConfig.tileUrl, userAgentPackageName: 'co.centrallogisticagv.app'),
                  if (activo != null && sitios.isNotEmpty)
                    PolylineLayer(polylines: [
                      Polyline(
                        points: rutaDemo(sitios.first.recogida ? DemoDatos.miUbicacion : activo.recogida.punto, sitios.first.lugar.punto),
                        strokeWidth: 6,
                        color: ColoresDomi.azul,
                        borderStrokeWidth: 3.5,
                        borderColor: Colors.white,
                        strokeJoin: StrokeJoin.round,
                        strokeCap: StrokeCap.round,
                      ),
                    ]),
                  MarkerLayer(markers: [
                    for (final s in [
                      ...sitios,
                      if (elegido != null && !sitios.any((x) => x.lugar.punto == elegido.lugar.punto)) elegido,
                    ])
                      Marker(
                        point: s.lugar.punto,
                        width: 40,
                        height: 52,
                        alignment: Alignment.topCenter,
                        child: GestureDetector(
                          onTap: () => setState(() => _elegido = s),
                          child: PinDestino(esRecogida: s.recogida),
                        ),
                      ),
                    Marker(
                      point: activo != null && !sitios.first.recogida ? activo.recogida.punto : DemoDatos.miUbicacion,
                      width: 56,
                      height: 56,
                      child: const PuntoYo(),
                    ),
                  ]),
                  const AtribucionMapa(),
                ],
              ),
            ),
            Positioned(
              top: 12,
              left: 16,
              right: 16,
              child: Column(children: [
                Material(
                  elevation: 4,
                  shadowColor: const Color(0x4014161F),
                  borderRadius: BorderRadius.circular(16),
                  child: TextField(
                    controller: _buscar,
                    focusNode: _foco,
                    onChanged: (_) => setState(() {}),
                    textInputAction: TextInputAction.search,
                    onSubmitted: (q) {
                      final r = _resultados(q);
                      if (r.isNotEmpty) {
                        _elegir(r.first);
                      } else if (q.trim().isNotEmpty) {
                        avisar(context, 'No encontramos esa dirección');
                      }
                    },
                    decoration: InputDecoration(
                      hintText: 'Buscar dirección...',
                      prefixIcon: const Icon(Icons.search, color: ColoresDomi.tinta),
                      suffixIcon: _buscar.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Borrar búsqueda',
                              icon: const Icon(Icons.close, color: ColoresDomi.gris),
                              onPressed: () {
                                _buscar.clear();
                                setState(() => _elegido = null);
                              },
                            ),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                    ),
                  ),
                ),
                if (resultados.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Material(
                    elevation: 6,
                    borderRadius: BorderRadius.circular(16),
                    clipBehavior: Clip.antiAlias,
                    child: Column(children: [
                      for (final s in resultados)
                        ListTile(
                          leading: Icon(Icons.location_on_outlined, color: s.recogida ? ColoresDomi.marca : ColoresDomi.rojo),
                          title: Text(s.lugar.direccion, style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text('${s.recogida ? 'Recogida' : 'Entrega'} · ${s.lugar.nombre} · #${s.pedidoId}'),
                          onTap: () => _elegir(s),
                        ),
                    ]),
                  ),
                ],
              ]),
            ),
            Positioned(
              right: 16,
              bottom: elegido != null ? 150 : 24,
              child: BotonFlotante(icono: Icons.my_location, descripcion: 'Centrar en mi ubicación', onTap: _centrar),
            ),
            if (elegido != null)
              Positioned(
                left: 16,
                right: 16,
                bottom: 16,
                child: _TarjetaSitio(
                  sitio: elegido,
                  onNavegar: () => abrirNavegacion(context, elegido.lugar, _e.prefs.mapa),
                ),
              ),
          ]);
        },
      ),
    );
  }
}

class _TarjetaSitio extends StatelessWidget {
  final _Sitio sitio;
  final VoidCallback onNavegar;
  const _TarjetaSitio({required this.sitio, required this.onNavegar});

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 6,
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: sitio.recogida ? ColoresDomi.marca50 : ColoresDomi.rojo50,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(sitio.recogida ? Icons.storefront_outlined : Icons.home_outlined,
                color: sitio.recogida ? ColoresDomi.marca : ColoresDomi.rojo),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(sitio.lugar.nombre, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
              Text(sitio.lugar.direccion, style: const TextStyle(fontSize: 13, color: ColoresDomi.tinta2)),
              Text('${sitio.recogida ? 'Recogida' : 'Entrega'} · #${sitio.pedidoId}',
                  style: const TextStyle(fontSize: 12, color: ColoresDomi.gris)),
            ]),
          ),
          const SizedBox(width: 8),
          BotonChico(texto: 'Ir', icono: Icons.navigation_outlined, onPressed: onNavegar),
        ]),
      ),
    );
  }
}
