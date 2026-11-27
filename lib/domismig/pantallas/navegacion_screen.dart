import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../demo/datos_demo.dart';
import '../estado.dart';
import '../modelos.dart';
import '../tema.dart';
import '../widgets/comunes.dart';
import '../widgets/mapa_domi.dart';

/// Abre la navegación hacia [destino] en Google Maps o Waze.
Future<void> abrirNavegacion(BuildContext context, Lugar destino, MapaPreferido app) async {
  final lat = destino.punto.latitude, lng = destino.punto.longitude;
  final uri = app == MapaPreferido.waze
      ? Uri.parse('https://waze.com/ul?ll=$lat,$lng&navigate=yes')
      : Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=two-wheeler');
  final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) {
    avisar(context, 'No se pudo abrir ${app == MapaPreferido.waze ? 'Waze' : 'Google Maps'}',
        icono: Icons.error_outline, color: ColoresDomi.rojoTinta);
  }
}

/// 8. Navegación hacia la recogida o hacia la entrega: mapa completo,
/// buscador de direcciones, tiempo y distancia, y abrir Google Maps o Waze.
class NavegacionScreen extends StatefulWidget {
  final Pedido pedido;
  final bool haciaRecogida;
  const NavegacionScreen({super.key, required this.pedido, required this.haciaRecogida});

  @override
  State<NavegacionScreen> createState() => _NavegacionScreenState();
}

class _NavegacionScreenState extends State<NavegacionScreen> {
  final _mapa = GlobalKey<MapaDomiState>();
  final _buscar = TextEditingController();
  final _foco = FocusNode();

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

  @override
  Widget build(BuildContext context) {
    final p = widget.pedido;
    final pick = widget.haciaRecogida;
    final destino = pick ? p.recogida : p.entrega;
    final km = pick ? p.ruta.recogidaKm : p.ruta.entregaKm;
    final min = pick ? p.ruta.recogidaMin : p.ruta.entregaMin;
    final pref = EstadoDomi.i.prefs.mapa;
    final top = MediaQuery.paddingOf(context).top;

    return Scaffold(
      body: Stack(children: [
        Positioned.fill(
          child: MapaDomi(
            key: _mapa,
            yo: pick ? DemoDatos.miUbicacion : p.recogida.punto,
            destino: destino.punto,
            esRecogida: pick,
            margen: EdgeInsets.fromLTRB(56, top + 90, 56, 330),
          ),
        ),
        // Volver + buscador
        Positioned(
          top: top + 10,
          left: 12,
          right: 12,
          child: Column(children: [
            Row(children: [
              BotonFlotante(icono: Icons.chevron_left, descripcion: 'Volver al pedido', onTap: () => Navigator.pop(context)),
              const SizedBox(width: 10),
              Expanded(
                child: Material(
                  elevation: 4,
                  shadowColor: const Color(0x4014161F),
                  borderRadius: BorderRadius.circular(16),
                  child: TextField(
                    controller: _buscar,
                    focusNode: _foco,
                    decoration: InputDecoration(
                      hintText: 'Buscar otra dirección',
                      prefixIcon: const Icon(Icons.search, color: ColoresDomi.gris),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                    ),
                  ),
                ),
              ),
            ]),
            if (_foco.hasFocus) ...[
              const SizedBox(height: 8),
              Material(
                elevation: 6,
                borderRadius: BorderRadius.circular(16),
                child: Column(children: [
                  _sugerencia(Icons.location_on_outlined, destino.direccion, 'Punto de ${pick ? 'recogida' : 'entrega'} · #${p.id}'),
                  _sugerencia(Icons.schedule, 'Cl. 93 # 14-20', 'Búsqueda reciente'),
                  _sugerencia(Icons.schedule, 'Cra. 11 # 98-07', 'Búsqueda reciente'),
                ]),
              ),
            ],
          ]),
        ),
        // Tarjeta inferior
        Positioned(
          left: 12,
          right: 12,
          bottom: 12 + MediaQuery.paddingOf(context).bottom,
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            BotonFlotante(
              icono: Icons.my_location,
              descripcion: 'Centrar en mi ubicación',
              onTap: () => _mapa.currentState?.recentrar(),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: const [BoxShadow(color: Color(0x3314161F), blurRadius: 34, offset: Offset(0, 14))],
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  pick ? const ChipDomi.naranja('Hacia la recogida') : const ChipDomi.tinta('Hacia la entrega'),
                  const Spacer(),
                  Text('$min min',
                      style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: ColoresDomi.azul)),
                  const SizedBox(width: 8),
                  Text('${km.toString().replaceAll('.', ',')} km',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: ColoresDomi.gris)),
                ]),
                const SizedBox(height: 12),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(padding: const EdgeInsets.only(top: 3), child: PuntoRuta(recogida: pick)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(destino.nombre,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
                      Text(destino.direccion, style: const TextStyle(fontSize: 14, color: ColoresDomi.tinta2)),
                    ]),
                  ),
                ]),
                const SizedBox(height: 14),
                SizedBox(
                  height: 56,
                  child: FilledButton.icon(
                    onPressed: () => abrirNavegacion(context, destino, pref),
                    icon: const Icon(Icons.navigation_outlined),
                    label: Text('Abrir navegación en ${pref == MapaPreferido.waze ? 'Waze' : 'Google Maps'}'),
                    style: FilledButton.styleFrom(
                      backgroundColor: ColoresDomi.azul,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: BotonContorno(
                      texto: 'Google Maps',
                      icono: Icons.map_outlined,
                      alto: 44,
                      onPressed: () => abrirNavegacion(context, destino, MapaPreferido.google),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: BotonContorno(
                      texto: 'Waze',
                      icono: Icons.map_outlined,
                      alto: 44,
                      onPressed: () => abrirNavegacion(context, destino, MapaPreferido.waze),
                    ),
                  ),
                ]),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _sugerencia(IconData icono, String titulo, String sub) => ListTile(
        leading: Icon(icono, color: ColoresDomi.gris),
        title: Text(titulo, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(sub),
        onTap: () {
          _foco.unfocus();
          _buscar.text = titulo;
          _mapa.currentState?.recentrar();
        },
      );
}
