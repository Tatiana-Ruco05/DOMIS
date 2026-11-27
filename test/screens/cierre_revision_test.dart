import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:central_logistica_gv/screens/cliente/cierre_revision_cliente.dart';
import 'package:central_logistica_gv/screens/cliente/rastreo_screen.dart';
import 'package:central_logistica_gv/screens/conductor/cierre_revision.dart';
import 'package:central_logistica_gv/contracts/trip_status.dart';

void main() {
  test('cierre_en_revision usa la vista de entrega', () {
    expect(rastreoVistaPara(TripStatus.cierreEnRevision), RastreoVista.entrega);
  });

  testWidgets('aviso previo: Volver al viaje devuelve false', (t) async {
    bool? r;
    await t.pumpWidget(MaterialApp(home: Builder(builder: (c) => TextButton(
        onPressed: () async => r = await avisarCierreFueraDeDestino(c), child: const Text('x')))));
    await t.tap(find.text('x'));
    await t.pumpAndSettle();
    await t.tap(find.text('Volver al pedido'));
    await t.pumpAndSettle();
    expect(r, false);
  });

  testWidgets('pantalla del cliente muestra las dos respuestas', (t) async {
    await t.pumpWidget(const MaterialApp(home: CierreRevisionClienteScreen(tripId: 1, distanciaKm: 5, justificacion: 'x')));
    expect(find.text('Sí, la recibí'), findsOneWidget);
    expect(find.text('No la recibí'), findsOneWidget);
  });
}
