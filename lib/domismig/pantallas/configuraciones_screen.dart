import 'package:flutter/material.dart';

import '../demo/datos_demo.dart';
import '../estado.dart';
import '../marca.dart';
import '../modelos.dart';
import '../tema.dart';
import '../widgets/comunes.dart';
import 'perfil_screen.dart';

/// 15. Configuraciones (solo lo pedido): preferencias de notificaciones,
/// mapa preferido, información de la app y ayuda y soporte.
class ConfiguracionesScreen extends StatelessWidget {
  const ConfiguracionesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final e = EstadoDomi.i;
    return Scaffold(
      backgroundColor: ColoresDomi.fondo2,
      appBar: barraDomi(context, 'Configuraciones'),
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
          Widget opcionMapa(MapaPreferido m, String t) => _FilaOpcion(
                titulo: t,
                subtitulo: 'Se abre al tocar “Abrir navegación”',
                seleccionado: p.mapa == m,
                onTap: () {
                  p.mapa = m;
                  e.guardarPrefs();
                },
              );
          return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
            const TituloGrupo('Notificaciones'),
            GrupoFilas(children: [
              interruptor(Icons.inventory_2_outlined, 'Nuevos pedidos', 'Aviso visual en pantalla', p.nuevos, (v) => p.nuevos = v),
              interruptor(Icons.refresh, 'Cambios en los pedidos', 'Dirección, valores o estado', p.cambios, (v) => p.cambios = v),
              interruptor(Icons.warning_amber_rounded, 'Alertas de servicio', 'Cancelaciones y avisos de la central', p.alertas,
                  (v) => p.alertas = v),
              interruptor(Icons.volume_up_outlined, 'Sonido', 'Suena al llegar un pedido nuevo', p.sonido, (v) => p.sonido = v),
            ]),
            const TituloGrupo('Mapa preferido'),
            GrupoFilas(children: [
              opcionMapa(MapaPreferido.google, 'Google Maps'),
              opcionMapa(MapaPreferido.waze, 'Waze'),
            ]),
            const TituloGrupo('Aplicación'),
            GrupoFilas(children: [
              const FilaInfo(
                icono: Icons.info_outline,
                rotulo: 'Información de la aplicación',
                valor: '${Marca.nombre} versión ${DemoDatos.versionApp}',
              ),
              FilaAccion(
                icono: Icons.help_outline,
                texto: 'Ayuda y soporte',
                subtitulo: 'Preguntas frecuentes y contacto con la central',
                onTap: () => _ayuda(context),
              ),
            ]),
          ]);
        },
      ),
    );
  }

  void _ayuda(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Ayuda y soporte', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
            const SizedBox(height: 8),
            const Text(
              'Contenido por definir contigo: preguntas frecuentes, canal de contacto con la central y horarios de atención.',
              style: TextStyle(fontSize: 15, color: ColoresDomi.gris),
            ),
            const SizedBox(height: 18),
            BotonContorno(texto: 'Cerrar', onPressed: () => Navigator.pop(c)),
          ]),
        ),
      ),
    );
  }
}

class _FilaInterruptor extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String subtitulo;
  final bool valor;
  final ValueChanged<bool> onChanged;
  const _FilaInterruptor({
    required this.icono,
    required this.titulo,
    required this.subtitulo,
    required this.valor,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return FilaAccion(
      icono: icono,
      texto: titulo,
      subtitulo: subtitulo,
      onTap: () => onChanged(!valor),
      alFinal: InterruptorDomi(valor: valor, etiqueta: titulo, onChanged: onChanged),
    );
  }
}

class _FilaOpcion extends StatelessWidget {
  final String titulo;
  final String subtitulo;
  final bool seleccionado;
  final VoidCallback onTap;
  const _FilaOpcion({required this.titulo, required this.subtitulo, required this.seleccionado, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: seleccionado,
      child: FilaAccion(
        icono: Icons.map_outlined,
        texto: titulo,
        subtitulo: subtitulo,
        onTap: onTap,
        alFinal: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: seleccionado ? ColoresDomi.naranja : const Color(0xFFB7BCC6), width: seleccionado ? 7 : 2),
          ),
        ),
      ),
    );
  }
}
