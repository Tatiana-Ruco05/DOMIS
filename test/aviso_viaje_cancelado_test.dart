import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:central_logistica_gv/core/navegador_global.dart';
import 'package:central_logistica_gv/screens/shared/aviso_viaje_cancelado.dart';

void main() {
  test('texto según quién canceló', () {
    expect(avisoViajeCancelado(canceladoPor: 'cliente', miRol: 'conductor', motivo: 'Me equivoqué')!.titulo,
        'El cliente canceló el pedido');
    expect(avisoViajeCancelado(canceladoPor: 'cliente', miRol: 'conductor', motivo: 'Me equivoqué')!.cuerpo,
        'Motivo: Me equivoqué');
    expect(avisoViajeCancelado(canceladoPor: 'conductor', miRol: 'cliente', reabierta: true)!.cuerpo,
        'Estamos buscando otro repartidor.');
    expect(avisoViajeCancelado(canceladoPor: 'admin', miRol: 'cliente')!.titulo, 'Soporte canceló el pedido');
    expect(avisoViajeCancelado(canceladoPor: null, miRol: 'cliente')!.titulo, 'El pedido fue cancelado');
    expect(avisoViajeCancelado(canceladoPor: 'conductor', miRol: 'conductor'), isNull);
    expect(avisoViajeCancelado(canceladoPor: 'sistema', miRol: 'cliente'), isNull);
  });

  testWidgets('el diálogo sale una sola vez y Entendido vuelve al inicio', (t) async {
    await t.pumpWidget(MaterialApp(
      navigatorKey: navegadorGlobal,
      home: const Scaffold(body: Text('inicio')),
    ));
    expect(avisarViajeCancelado(viajeId: 'v1', miRol: 'conductor', canceladoPor: 'cliente', motivo: 'Ya no lo necesito'), isTrue);
    await t.pumpAndSettle();
    expect(find.text('El cliente canceló el pedido'), findsOneWidget);
    expect(find.text('Motivo: Ya no lo necesito'), findsOneWidget);
    // Segundo camino (sondeo): no duplica.
    expect(avisarViajeCancelado(viajeId: 'v1', miRol: 'conductor', canceladoPor: 'cliente'), isTrue);
    await t.pumpAndSettle();
    expect(find.text('El cliente canceló el pedido'), findsOneWidget);
    await t.tap(find.text('Entendido'));
    await t.pumpAndSettle();
    expect(find.text('El cliente canceló el pedido'), findsNothing);
    expect(find.text('inicio'), findsOneWidget);
    // Cancelación propia: no se muestra.
    marcarViajeAvisado('v2');
    expect(avisarViajeCancelado(viajeId: 'v2', miRol: 'conductor', canceladoPor: null), isTrue);
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });
}
