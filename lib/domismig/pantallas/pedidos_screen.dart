import 'package:flutter/material.dart';

import '../estado.dart';
import '../tema.dart';
import '../widgets/comunes.dart';
import 'inicio_screen.dart';

/// 4. Pedidos nuevos (lista completa). Se actualiza manualmente o llega
/// automáticamente cuando la central asigna uno nuevo.
class PedidosScreen extends StatelessWidget {
  const PedidosScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final e = EstadoDomi.i;
    return Scaffold(
      appBar: barraDomi(context, 'Pedidos nuevos', acciones: [BotonRefrescar(), const SizedBox(width: 6)]),
      body: ListenableBuilder(
        listenable: e,
        builder: (context, _) {
          if (e.activo != null) {
            // Regla: con un pedido activo no se muestran pedidos nuevos para aceptar.
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (context.mounted && ModalRoute.of(context)?.isCurrent == true) Navigator.of(context).maybePop();
            });
          }
          return RefreshIndicator(
            color: ColoresDomi.naranja,
            onRefresh: e.refrescar,
            child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
              if (e.conectado) const _FranjaEnVivo(),
              ...bloquePedidos(context),
            ]),
          );
        },
      ),
    );
  }
}

class _FranjaEnVivo extends StatelessWidget {
  const _FranjaEnVivo();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: ColoresDomi.verde50, borderRadius: BorderRadius.circular(14)),
      child: const Row(children: [
        PuntoEstado(activo: true),
        SizedBox(width: 8),
        Expanded(
          child: Text('Los pedidos llegan automáticamente mientras estés conectado',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ColoresDomi.verdeTinta)),
        ),
      ]),
    );
  }
}
