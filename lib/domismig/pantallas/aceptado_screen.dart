import 'package:flutter/material.dart';

import '../estado.dart';
import '../tema.dart';
import '../widgets/comunes.dart';
import '../widgets/controles.dart';

/// 5. "¡Pedido aceptado!" → Continuar lleva a la recogida.
class AceptadoScreen extends StatelessWidget {
  const AceptadoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final e = EstadoDomi.i;
    final p = e.activo;
    void continuar() {
      e.irARecogida();
      e.pestana.value = 0;
      Navigator.of(context).popUntil((r) => r.isFirst);
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) continuar();
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(children: [
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(28, 40, 28, 12),
                  child: Column(children: [
                    const ChuloAnimado(),
                    const SizedBox(height: 26),
                    const _Aparece(
                      retraso: 350,
                      child: Text('¡Pedido aceptado!',
                          style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
                    ),
                    const SizedBox(height: 10),
                    const _Aparece(
                      retraso: 450,
                      child: Text('Dirígete al punto de recogida para continuar',
                          textAlign: TextAlign.center, style: TextStyle(fontSize: 17, color: ColoresDomi.tinta2)),
                    ),
                    if (p != null) ...[
                      const SizedBox(height: 28),
                      _Aparece(
                        retraso: 550,
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(color: ColoresDomi.fondo2, borderRadius: BorderRadius.circular(20)),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('#${p.id}',
                                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
                            const SizedBox(height: 12),
                            ParadasRuta.dePedido(p, mini: true),
                          ]),
                        ),
                      ),
                    ],
                  ]),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: BotonDomi(texto: 'Continuar', icono: Icons.arrow_forward, onPressed: continuar),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Sube y aparece con un pequeño retraso.
class _Aparece extends StatelessWidget {
  final int retraso;
  final Widget child;
  const _Aparece({required this.retraso, required this.child});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 500 + retraso),
      curve: Interval(retraso / (500 + retraso), 1, curve: Curves.easeOut),
      builder: (_, v, c) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 16 * (1 - v)), child: c)),
      child: child,
    );
  }
}
