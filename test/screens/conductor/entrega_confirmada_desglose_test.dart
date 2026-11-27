import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:central_logistica_gv/screens/conductor/entrega_confirmada_screen.dart';

import '../../helpers/fake_api.dart';

/// "¡Entrega confirmada!" con ayuda: la comisión (10 %) solo se cobra sobre
/// el viaje, la ayuda va libre. $50.000 + $20.000 → comisión $5.000, quedan $65.000.
void main() {
  testWidgets('desglose Viaje · Ayuda (sin comisión) · Comisión · Te queda', (tester) async {
    pantallaAlta(tester);
    await tester.pumpWidget(const MaterialApp(
      home: EntregaConfirmadaScreen(
        nombreCliente: 'Laura',
        precioAcordado: '\$70.000',
        viaje: '\$50.000',
        ayuda: '\$20.000',
        comision: '−\$5.000',
        porcentajeComision: '10%',
        gananciaTotal: '\$65.000',
        origen: 'Calle 5 # 10-20 · Centro',
        destino: 'Carrera 9 # 20-30 · La Esmeralda',
        viajeId: '111',
      ),
    ));
    await tester.pump();

    expect(find.text('¡Entrega confirmada!'), findsOneWidget);
    expect(find.text('Pedido'), findsOneWidget);
    expect(find.text('\$50.000'), findsOneWidget);
    expect(find.text('Ayuda para cargar'), findsOneWidget);
    expect(find.text('\$20.000'), findsOneWidget);
    expect(find.text('Sin comisión'), findsOneWidget);
    expect(find.text('Comisión 10% (solo del pedido)'), findsOneWidget);
    expect(find.text('−\$5.000'), findsOneWidget);
    expect(find.text('Te queda'), findsOneWidget);
    expect(find.text('\$65.000'), findsOneWidget);
    // El total acordado no se muestra como si fuera la base de la comisión.
    expect(find.text('\$70.000'), findsNothing);
    expect(find.text('Calle 5 # 10-20 · Centro'), findsOneWidget);
  });

  testWidgets('sin ayuda no aparece la fila ni la aclaración', (tester) async {
    pantallaAlta(tester);
    await tester.pumpWidget(const MaterialApp(
      home: EntregaConfirmadaScreen(
        viaje: '\$50.000',
        comision: '−\$5.000',
        gananciaTotal: '\$45.000',
      ),
    ));
    await tester.pump();
    expect(find.text('Ayuda para cargar'), findsNothing);
    expect(find.text('Sin comisión'), findsNothing);
    expect(find.text('Comisión 10%'), findsOneWidget);
    expect(find.text('\$45.000'), findsOneWidget);
  });
}
