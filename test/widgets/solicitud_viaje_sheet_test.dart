import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:central_logistica_gv/widgets/solicitud_viaje_sheet.dart';

import '../helpers/fake_api.dart';

/// Hoja "Nueva solicitud" de 60 s: se cierra sola al vencer, pero si el
/// conductor la toca se queda abierta.
void main() {
  final viaje = {
    'id': 5,
    'estado': 'buscando_conductor',
    'precioEstimado': 50000,
    'montoAyuda': 20000,
    'origen': {'direccion': 'Calle 5 # 10-20, Centro, Popayán', 'lat': 2.44, 'lng': -76.6},
    'destino': {'direccion': 'Carrera 9 # 20-30, La Esmeralda, Popayán', 'lat': 2.46, 'lng': -76.59},
  };

  Future<void> abrirHoja(WidgetTester tester) async {
    pantallaAlta(tester);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (ctx) => ElevatedButton(
            onPressed: () => showModalBottomSheet(
              context: ctx,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (_) => SolicitudViajeSheet(
                tripId: '5',
                resumen: viaje,
                onVer: () {},
                duracion: const Duration(seconds: 2),
              ),
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('abrir'));
    await avanzar(tester, 1);
    expect(find.text('Nueva solicitud'), findsOneWidget);
  }

  testWidgets('sin tocarla se cierra al vencer la cuenta atrás', (tester) async {
    await conApiFalsa((req) => jsonResp(req.url.path.endsWith('/trips/5') ? viaje : {}), () async {
      await abrirHoja(tester);
      expect(find.text('\$50.000'), findsOneWidget);
      expect(find.text('+ Ayuda \$20.000'), findsOneWidget);
      await avanzar(tester, 3);
      expect(find.text('Nueva solicitud'), findsNothing);
    });
  });

  testWidgets('si el conductor la toca no se cierra sola', (tester) async {
    await conApiFalsa((req) => jsonResp(req.url.path.endsWith('/trips/5') ? viaje : {}), () async {
      await abrirHoja(tester);
      await tester.tap(find.text('El cliente ofrece'));
      await avanzar(tester, 3);
      expect(find.text('Nueva solicitud'), findsOneWidget);
      expect(find.text('Ignorar'), findsOneWidget);
      expect(find.text('Ver y ofertar'), findsOneWidget);
    });
  });
}
