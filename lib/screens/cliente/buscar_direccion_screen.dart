import 'dart:async';

import 'package:flutter/material.dart';

import '../shared/ui_compartida.dart' show ColoresApp;

/// Pantalla completa para buscar una dirección (recogida o entrega).
///
/// Devuelve por `Navigator.pop`:
/// - un `Map` de Nominatim (`lat`, `lon`, `display_name`, `place_id`) al elegir un resultado;
/// - [BuscarDireccionScreen.miUbicacion] o [BuscarDireccionScreen.elegirEnMapa] si toca esos botones;
/// - `null` si cierra.
class BuscarDireccionScreen extends StatefulWidget {
  const BuscarDireccionScreen({
    super.key,
    required this.esOrigen,
    required this.buscar,
    required this.distanciaDe,
    this.recientes = const [],
  });

  static const miUbicacion = 'auto';
  static const elegirEnMapa = 'map';

  final bool esOrigen;
  final Future<List<Map<String, dynamic>>> Function(String q) buscar;
  /// Texto de distancia ("1,2 km") para un resultado, o null si no se puede calcular.
  final String? Function(Map<String, dynamic> lugar) distanciaDe;
  final List<Map<String, dynamic>> recientes;

  @override
  State<BuscarDireccionScreen> createState() => _BuscarDireccionScreenState();
}

class _BuscarDireccionScreenState extends State<BuscarDireccionScreen> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  List<Map<String, dynamic>> _resultados = const [];
  bool _buscando = false;
  bool _sinResultados = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onCambio(String v) {
    _debounce?.cancel();
    final q = v.trim();
    if (q.length < 3) {
      setState(() {
        _resultados = const [];
        _buscando = false;
        _sinResultados = false;
      });
      return;
    }
    setState(() => _buscando = true);
    _debounce = Timer(const Duration(milliseconds: 400), () => _buscar(q));
  }

  Future<void> _buscar(String q) async {
    List<Map<String, dynamic>> data;
    try {
      data = await widget.buscar(q);
    } catch (_) {
      data = const [];
    }
    if (!mounted || _ctrl.text.trim() != q) return;
    setState(() {
      _resultados = data;
      _buscando = false;
      _sinResultados = data.isEmpty;
    });
  }

  @override
  Widget build(BuildContext context) {
    final q = _ctrl.text.trim().toLowerCase();
    final ids = _resultados.map((m) => m['place_id']).toSet();
    final recientes = widget.recientes
        .where((m) => q.isEmpty || '${m['display_name']}'.toLowerCase().contains(q))
        .where((m) => !ids.contains(m['place_id']))
        .take(5)
        .toList();
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(children: [
                InkWell(
                  key: const Key('buscar_direccion_cerrar'),
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(color: Color(0xFFF1F4F8), shape: BoxShape.circle),
                    child: const Icon(Icons.close, size: 20, color: ColoresApp.textoOscuro),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    widget.esOrigen ? '¿Dónde recogemos?' : '¿A dónde lo llevamos?',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: ColoresApp.textoOscuro),
                  ),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: TextField(
                key: const Key('buscar_direccion_campo'),
                controller: _ctrl,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: _onCambio,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: ColoresApp.textoOscuro),
                decoration: InputDecoration(
                  hintText: 'Calle, barrio o lugar',
                  hintStyle: const TextStyle(color: ColoresApp.textoSecundario, fontWeight: FontWeight.w400),
                  prefixIcon: const Icon(Icons.search, color: ColoresApp.textoSecundario),
                  suffixIcon: _ctrl.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.cancel, color: Color(0xFFB8C2CF)),
                          onPressed: () {
                            _ctrl.clear();
                            _onCambio('');
                          },
                        ),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                  enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: ColoresApp.azul, width: 2)),
                  focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: ColoresApp.azul, width: 2)),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: Row(children: [
                Expanded(child: _accion(Icons.my_location_rounded, 'Mi ubicación', BuscarDireccionScreen.miUbicacion)),
                const SizedBox(width: 10),
                Expanded(child: _accion(Icons.map_outlined, 'Elegir en el mapa', BuscarDireccionScreen.elegirEnMapa)),
              ]),
            ),
            if (_buscando) const LinearProgressIndicator(minHeight: 2, color: ColoresApp.azul, backgroundColor: Colors.white),
            Expanded(
              child: ListView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.only(bottom: 16),
                children: [
                  if (_resultados.isNotEmpty) ...[
                    _seccion('Resultados en Popayán'),
                    for (var i = 0; i < _resultados.length; i++) _fila(_resultados[i], destacada: i == 0),
                  ] else if (_sinResultados && !_buscando)
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 20, 16, 8),
                      child: Text('No encontramos esa dirección. Prueba con otra o elige en el mapa.',
                          style: TextStyle(fontSize: 13, color: ColoresApp.textoSecundario)),
                    ),
                  if (recientes.isNotEmpty) ...[
                    _seccion('Recientes'),
                    for (final m in recientes) _fila(m, reciente: true),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _accion(IconData icono, String texto, String valor) {
    return OutlinedButton.icon(
      onPressed: () => Navigator.pop(context, valor),
      icon: Icon(icono, size: 18),
      label: Text(texto, maxLines: 1, overflow: TextOverflow.ellipsis),
      style: OutlinedButton.styleFrom(
        foregroundColor: ColoresApp.azul,
        minimumSize: const Size(0, 42),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        side: const BorderSide(color: ColoresApp.bordeCampo),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _seccion(String titulo) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
        child: Text(titulo, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: ColoresApp.textoSecundario)),
      );

  Widget _fila(Map<String, dynamic> item, {bool reciente = false, bool destacada = false}) {
    final partes = (item['display_name'] as String? ?? '').split(', ');
    final km = widget.distanciaDe(item);
    return InkWell(
      onTap: () => Navigator.pop(context, item),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: destacada ? const Color(0xFFF4F8FF) : null,
          border: const Border(bottom: BorderSide(color: Color(0xFFEEF1F5))),
        ),
        child: Row(children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: destacada ? const Color(0xFFE8F0FD) : const Color(0xFFF1F4F8), shape: BoxShape.circle),
            child: Icon(reciente ? Icons.history : Icons.place_outlined,
                size: 20, color: destacada ? ColoresApp.azul : ColoresApp.textoSecundario),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(partes.first,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: ColoresApp.textoOscuro)),
              if (partes.length > 1)
                Text(partes.skip(1).take(3).join(', '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, color: ColoresApp.textoSecundario)),
            ]),
          ),
          if (km != null) ...[
            const SizedBox(width: 10),
            Text(km, style: const TextStyle(fontSize: 12, color: ColoresApp.textoSecundario)),
          ],
        ]),
      ),
    );
  }
}
