import 'package:flutter/material.dart';

import '../estado.dart';
import '../formato.dart';
import '../modelos.dart';
import '../tema.dart';
import '../widgets/comunes.dart';
import '../widgets/controles.dart';

/// 10. Entrega completada: animación, resumen y botones para volver al
/// inicio o ver el pedido en el historial.
class EntregadoScreen extends StatelessWidget {
  final PedidoHistorial entrega;
  const EntregadoScreen({super.key, required this.entrega});

  @override
  Widget build(BuildContext context) {
    final e = EstadoDomi.i;
    void salir(int pestana) {
      e.pestana.value = pestana;
      Navigator.of(context).popUntil((r) => r.isFirst);
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) salir(0);
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(children: [
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(28, 40, 28, 12),
                  child: Column(children: [
                    const SizedBox(
                      width: 300,
                      height: 170,
                      child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                        Positioned(child: Confeti()),
                        ChuloAnimado(),
                      ]),
                    ),
                    const SizedBox(height: 18),
                    const Text('Entregado',
                        style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: ColoresDomi.tinta)),
                    const SizedBox(height: 8),
                    Text(
                      entrega.domicilio != null ? 'Tus ganancias por este\nservicio son:' : 'El pedido #${entrega.id} pasó a tu historial.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 17, color: ColoresDomi.tinta2),
                    ),
                    if (entrega.domicilio != null)
                      Text(pesos(entrega.domicilio),
                          style: const TextStyle(
                              fontSize: 38,
                              fontWeight: FontWeight.w800,
                              color: ColoresDomi.marca600,
                              fontFeatures: [FontFeature.tabularFigures()])),
                    const SizedBox(height: 8),
                    const _MotoMonedas(),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      decoration: BoxDecoration(color: ColoresDomi.fondo2, borderRadius: BorderRadius.circular(20)),
                      child: Column(children: [
                        _fila('Pedido', '#${entrega.id}'),
                        const Divider(height: 1, color: ColoresDomi.linea),
                        _fila('Hora de entrega', hora(entrega.fecha)),
                        const Divider(height: 1, color: ColoresDomi.linea),
                        _fila('Evidencia', entrega.conFoto ? 'Con fotografía' : 'Sin fotografía'),
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Column(children: [
                BotonDomi(texto: 'Aceptar', onPressed: () => salir(0)),
                const SizedBox(height: 4),
                TextButton(
                  onPressed: () => salir(1),
                  style: TextButton.styleFrom(
                    foregroundColor: ColoresDomi.tinta,
                    minimumSize: const Size(double.infinity, 52),
                    textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  child: const Text('Ver en historial'),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _fila(String a, String b) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(children: [
          Text(a, style: const TextStyle(fontSize: 14, color: ColoresDomi.gris)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(b,
                textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
          ),
        ]),
      );
}

/// Moto con monedas alrededor (ilustración de ganancias).
class _MotoMonedas extends StatelessWidget {
  const _MotoMonedas();

  @override
  Widget build(BuildContext context) {
    Widget moneda(double t) => Container(
          width: t,
          height: t,
          decoration: BoxDecoration(
            color: const Color(0xFFF2B33D),
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFD99A1E), width: 2),
          ),
          child: Icon(Icons.attach_money, size: t * 0.6, color: Colors.white),
        );
    return ExcludeSemantics(
      child: SizedBox(
        width: 260,
        height: 110,
        child: Stack(alignment: Alignment.center, children: [
          const Icon(Icons.delivery_dining, size: 104, color: ColoresDomi.marca),
          Positioned(left: 8, bottom: 10, child: moneda(34)),
          Positioned(left: 40, top: 6, child: moneda(22)),
          Positioned(right: 10, bottom: 6, child: moneda(38)),
          Positioned(right: 36, top: 0, child: moneda(26)),
        ]),
      ),
    );
  }
}
