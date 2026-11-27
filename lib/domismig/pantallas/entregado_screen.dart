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
                    const Text('¡Entrega completada!',
                        style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: ColoresDomi.tinta)),
                    const SizedBox(height: 10),
                    Text.rich(
                      TextSpan(children: [
                        const TextSpan(text: 'El pedido '),
                        TextSpan(text: '#${entrega.id}', style: const TextStyle(fontWeight: FontWeight.w700)),
                        const TextSpan(text: ' quedó como '),
                        const TextSpan(text: 'Entregado', style: TextStyle(fontWeight: FontWeight.w700)),
                        const TextSpan(text: ' y pasó a tu historial.'),
                      ]),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 17, color: ColoresDomi.tinta2),
                    ),
                    const SizedBox(height: 24),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      decoration: BoxDecoration(color: ColoresDomi.fondo2, borderRadius: BorderRadius.circular(20)),
                      child: Column(children: [
                        _fila('Valor del domicilio', pesos(entrega.domicilio), verde: entrega.domicilio != null),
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
                BotonDomi(texto: 'Volver al inicio', onPressed: () => salir(0)),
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

  Widget _fila(String a, String b, {bool verde = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(children: [
          Text(a, style: const TextStyle(fontSize: 14, color: ColoresDomi.gris)),
          const Spacer(),
          Text(b, style: TextStyle(fontWeight: FontWeight.w700, color: verde ? ColoresDomi.verde : ColoresDomi.tinta)),
        ]),
      );
}
