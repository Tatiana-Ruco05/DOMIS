import 'package:flutter/material.dart';

import '../demo/datos_demo.dart';
import '../estado.dart';
import '../marca.dart';
import '../modelos.dart';
import '../tema.dart';
import '../widgets/comunes.dart';
import 'perfil_screen.dart';

/// 15. Ajustes: notificaciones (interruptor general y detalle), mapa
/// preferido, idioma, modo oscuro, privacidad y "Acerca de".
class ConfiguracionesScreen extends StatelessWidget {
  const ConfiguracionesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final e = EstadoDomi.i;
    return Scaffold(
      backgroundColor: ColoresDomi.fondo2,
      appBar: barraDomi(context, 'Ajustes'),
      body: ListenableBuilder(
        listenable: e,
        builder: (context, _) {
          final p = e.prefs;
          return ListView(padding: const EdgeInsets.only(top: 16, bottom: 24), children: [
            GrupoFilas(children: [
              _FilaInterruptor(
                icono: Icons.notifications_none,
                titulo: 'Notificaciones',
                subtitulo: 'Toca para elegir qué avisos recibir',
                valor: p.notificaciones,
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AvisosScreen())),
                onChanged: (v) {
                  p.notificaciones = v;
                  e.guardarPrefs();
                },
              ),
              FilaAccion(
                icono: Icons.map_outlined,
                texto: 'Mapa preferido',
                subtitulo: p.mapa == MapaPreferido.waze ? 'Waze' : 'Google Maps',
                onTap: () => _elegirMapa(context),
              ),
              FilaAccion(
                icono: Icons.language,
                texto: 'Idioma',
                subtitulo: 'Español',
                onTap: () => _idioma(context),
              ),
              _FilaInterruptor(
                icono: Icons.dark_mode_outlined,
                titulo: 'Modo oscuro',
                subtitulo: p.modoOscuro ? 'Activado (pendiente de diseño)' : 'Desactivado',
                valor: p.modoOscuro,
                onChanged: (v) {
                  p.modoOscuro = v;
                  e.guardarPrefs();
                  if (v) avisar(context, 'Preferencia guardada. Los colores oscuros llegan con su diseño.');
                },
              ),
              FilaAccion(
                icono: Icons.shield_outlined,
                texto: 'Privacidad',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PrivacidadScreen())),
              ),
              FilaAccion(
                icono: Icons.info_outline,
                texto: 'Acerca de ${Marca.nombre}',
                onTap: () => _acercaDe(context),
              ),
            ]),
          ]);
        },
      ),
    );
  }

  void _hoja(BuildContext context, String titulo, List<Widget> contenido) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(titulo, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
            const SizedBox(height: 10),
            ...contenido,
            const SizedBox(height: 18),
            BotonContorno(texto: 'Cerrar', onPressed: () => Navigator.pop(c)),
          ]),
        ),
      ),
    );
  }

  void _elegirMapa(BuildContext context) {
    final e = EstadoDomi.i;
    _hoja(context, 'Mapa preferido', [
      const Text('Se abre al tocar “Navegar” o “Ir”.', style: TextStyle(fontSize: 15, color: ColoresDomi.gris)),
      const SizedBox(height: 8),
      ListenableBuilder(
        listenable: e,
        builder: (_, __) => Column(children: [
          for (final (m, t) in [(MapaPreferido.google, 'Google Maps'), (MapaPreferido.waze, 'Waze')])
            _FilaOpcion(
              titulo: t,
              seleccionado: e.prefs.mapa == m,
              onTap: () {
                e.prefs.mapa = m;
                e.guardarPrefs();
              },
            ),
        ]),
      ),
    ]);
  }

  void _idioma(BuildContext context) {
    _hoja(context, 'Idioma', [
      _FilaOpcion(titulo: 'Español', seleccionado: true, onTap: () {}),
      const SizedBox(height: 6),
      const Text('Por ahora la app solo está disponible en español.', style: TextStyle(fontSize: 14, color: ColoresDomi.gris)),
    ]);
  }

  void _acercaDe(BuildContext context) {
    _hoja(context, 'Acerca de ${Marca.nombre}', [
      const Text(Marca.eslogan, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ColoresDomi.marca600)),
      const SizedBox(height: 6),
      const Text('Versión ${DemoDatos.versionApp}', style: TextStyle(fontSize: 15, color: ColoresDomi.gris)),
      if (kModoDemo)
        const Text('Versión de prueba: usa datos ficticios y no se conecta al servidor.',
            style: TextStyle(fontSize: 14, color: ColoresDomi.gris)),
    ]);
  }
}

/// Detalle de las notificaciones (lo que antes estaba en Configuraciones).
class AvisosScreen extends StatelessWidget {
  const AvisosScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final e = EstadoDomi.i;
    return Scaffold(
      backgroundColor: ColoresDomi.fondo2,
      appBar: barraDomi(context, 'Notificaciones'),
      body: ListenableBuilder(
        listenable: e,
        builder: (context, _) {
          final p = e.prefs;
          Widget interruptor(IconData i, String t, String s, bool v, void Function(bool) set) => _FilaInterruptor(
                icono: i,
                titulo: t,
                subtitulo: s,
                valor: v,
                onChanged: (x) {
                  set(x);
                  e.guardarPrefs();
                },
              );
          return ListView(padding: const EdgeInsets.only(top: 16, bottom: 24), children: [
            GrupoFilas(children: [
              interruptor(Icons.inventory_2_outlined, 'Nuevos pedidos', 'Aviso visual en pantalla', p.nuevos, (v) => p.nuevos = v),
              interruptor(Icons.refresh, 'Cambios en los pedidos', 'Dirección, valores o estado', p.cambios, (v) => p.cambios = v),
              interruptor(Icons.warning_amber_rounded, 'Alertas de servicio', 'Cancelaciones y avisos de la central', p.alertas,
                  (v) => p.alertas = v),
              interruptor(Icons.volume_up_outlined, 'Sonido', 'Suena al llegar un pedido nuevo', p.sonido, (v) => p.sonido = v),
            ]),
          ]);
        },
      ),
    );
  }
}

/// Privacidad: qué datos usa la app y para qué.
class PrivacidadScreen extends StatelessWidget {
  const PrivacidadScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Widget punto(IconData i, String t, String s) => FilaAccion(icono: i, texto: t, subtitulo: s, onTap: () {}, alFinal: const SizedBox());
    return Scaffold(
      backgroundColor: ColoresDomi.fondo2,
      appBar: barraDomi(context, 'Privacidad'),
      body: ListView(padding: const EdgeInsets.only(top: 16, bottom: 24), children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Text('Estos son los datos que usa la app mientras trabajas:',
              style: TextStyle(fontSize: 15, color: ColoresDomi.tinta2)),
        ),
        GrupoFilas(children: [
          punto(Icons.my_location, 'Tu ubicación', 'Para asignarte pedidos cercanos y mostrar la ruta. Solo con la cuenta activa.'),
          punto(Icons.photo_camera_outlined, 'Fotos de entrega', 'La foto de evidencia es opcional y solo la ve la central.'),
          punto(Icons.phone_outlined, 'Teléfono y correo', 'Para que la central y los clientes puedan contactarte.'),
          punto(Icons.badge_outlined, 'Documento de identidad', 'La app nunca muestra tu número de cédula.'),
        ]),
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: Text(
            'Texto de prueba: la política de tratamiento de datos definitiva (Ley 1581 de 2012) la debe aprobar la empresa.',
            style: TextStyle(fontSize: 13, color: ColoresDomi.gris),
          ),
        ),
      ]),
    );
  }
}

class _FilaInterruptor extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String subtitulo;
  final bool valor;
  final ValueChanged<bool> onChanged;

  /// Si se da, tocar la fila hace esto (el interruptor sigue cambiando el valor).
  final VoidCallback? onTap;
  const _FilaInterruptor({
    required this.icono,
    required this.titulo,
    required this.subtitulo,
    required this.valor,
    required this.onChanged,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return FilaAccion(
      icono: icono,
      texto: titulo,
      subtitulo: subtitulo,
      onTap: onTap ?? () => onChanged(!valor),
      alFinal: InterruptorDomi(valor: valor, etiqueta: titulo, onChanged: onChanged),
    );
  }
}

class _FilaOpcion extends StatelessWidget {
  final String titulo;
  final bool seleccionado;
  final VoidCallback onTap;
  const _FilaOpcion({required this.titulo, required this.seleccionado, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: seleccionado,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          child: Row(children: [
            Expanded(
              child: Text(titulo, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ColoresDomi.tinta)),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: seleccionado ? ColoresDomi.marca : const Color(0xFFB7BCC6), width: seleccionado ? 7 : 2),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
