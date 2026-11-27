import 'package:flutter/material.dart';

import '../estado.dart';
import '../formato.dart';
import '../modelos.dart';
import '../tema.dart';
import '../widgets/comunes.dart';
import 'configuraciones_screen.dart';

/// 13. Notificaciones: nuevos pedidos, cambios, alertas y avisos del sistema.
class NotificacionesScreen extends StatelessWidget {
  const NotificacionesScreen({super.key});

  static (IconData, Color, Color) _estilo(TipoNotif t) => switch (t) {
        TipoNotif.nuevo => (Icons.inventory_2_outlined, ColoresDomi.naranjaTinta, ColoresDomi.naranja50),
        TipoNotif.cambio => (Icons.refresh, ColoresDomi.azul, ColoresDomi.azul50),
        TipoNotif.alerta => (Icons.warning_amber_rounded, ColoresDomi.rojo, ColoresDomi.rojo50),
        TipoNotif.sistema => (Icons.account_balance_wallet_outlined, ColoresDomi.gris, ColoresDomi.fondo2),
      };

  @override
  Widget build(BuildContext context) {
    final e = EstadoDomi.i;
    return ListenableBuilder(
      listenable: e,
      builder: (context, _) {
        final grupos = <String, List<Notificacion>>{};
        for (final n in e.notificaciones) {
          grupos.putIfAbsent(grupoCorto(n.creadaEn), () => []).add(n);
        }
        return Scaffold(
          appBar: barraDomi(context, 'Notificaciones', acciones: [
            if (e.sinLeer > 0)
              TextButton(
                onPressed: e.marcarLeidas,
                style: TextButton.styleFrom(foregroundColor: ColoresDomi.azul, textStyle: const TextStyle(fontWeight: FontWeight.w700)),
                child: const Text('Marcar leídas'),
              ),
            const SizedBox(width: 6),
          ]),
          body: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
            Container(
              margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
              decoration: BoxDecoration(color: ColoresDomi.fondo2, borderRadius: BorderRadius.circular(14)),
              child: Row(children: [
                Icon(e.prefs.sonido ? Icons.volume_up_outlined : Icons.volume_off_outlined, size: 20, color: ColoresDomi.tinta2),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('Sonido ${e.prefs.sonido ? 'activado' : 'desactivado'} para avisos de pedidos',
                      style: const TextStyle(fontSize: 13, color: ColoresDomi.tinta2)),
                ),
                TextButton(
                  onPressed: () =>
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ConfiguracionesScreen())),
                  style: TextButton.styleFrom(foregroundColor: ColoresDomi.azul, textStyle: const TextStyle(fontWeight: FontWeight.w700)),
                  child: const Text('Cambiar'),
                ),
              ]),
            ),
            for (final g in grupos.entries) ...[
              TituloGrupo(g.key),
              for (final n in g.value) _item(n),
            ],
          ]),
        );
      },
    );
  }

  Widget _item(Notificacion n) {
    final (icono, color, fondo) = _estilo(n.tipo);
    return Container(
      color: n.leida ? null : const Color(0xFFFFF8F3),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(14)),
          child: Icon(icono, color: color, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(n.titulo, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
            const SizedBox(height: 2),
            Text(n.texto, style: const TextStyle(fontSize: 14, color: ColoresDomi.tinta2)),
            const SizedBox(height: 4),
            Text(haceCuanto(n.creadaEn), style: const TextStyle(fontSize: 12, color: ColoresDomi.gris)),
          ]),
        ),
        if (!n.leida)
          Semantics(
            label: 'Sin leer',
            child: Container(
              margin: const EdgeInsets.only(top: 6, left: 8),
              width: 10,
              height: 10,
              decoration: const BoxDecoration(color: ColoresDomi.naranja, shape: BoxShape.circle),
            ),
          ),
      ]),
    );
  }
}
