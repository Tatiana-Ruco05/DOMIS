import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:central_logistica_gv/core/navegador_global.dart';
import 'package:central_logistica_gv/screens/shared/mis_sanciones_screen.dart';
import 'package:central_logistica_gv/services/api/http_client.dart';

import '../../helpers/fake_api.dart';

void main() {
  testWidgets('Mis sanciones: lista y apela con mínimo 20 caracteres', (tester) async {
    pantallaAlta(tester);
    final log = <http.Request>[];
    await conApiFalsa((req) {
      if (req.method == 'POST') return jsonResp({'ok': true});
      return jsonResp([
        {'id': 7, 'tipo': 'suspension', 'tipoLabel': 'Suspensión', 'motivo': 'Cancelación abusiva', 'estado': 'activa', 'hasta': null},
      ]);
    }, () async {
      await tester.pumpWidget(const MaterialApp(home: MisSancionesScreen()));
      await tester.pumpAndSettle();
      expect(find.text('Suspensión'), findsOneWidget);
      expect(find.text('Cancelación abusiva'), findsOneWidget);

      await tester.tap(find.text('Apelar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'muy corto');
      await tester.pump();
      // Con menos de 20 caracteres no se envía nada.
      await tester.tap(find.text('Enviar apelación'));
      await tester.pumpAndSettle();
      expect(log.where((r) => r.method == 'POST'), isEmpty);

      await tester.enterText(find.byType(TextField), 'Fue un error, el cliente no estaba en el sitio.');
      await tester.tap(find.text('Enviar apelación'));
      await tester.pumpAndSettle();
      expect(log.where((r) => r.method == 'POST' && r.url.path == '/api/users/sanciones/7/apelar'), hasLength(1));
      expect(find.text('Apelación enviada'), findsOneWidget);
    }, log: log);
  });

  testWidgets('SANCION_ACTIVA: el hook muestra el diálogo con el mensaje y "Ver y apelar"', (tester) async {
    await tester.pumpWidget(MaterialApp(navigatorKey: navegadorGlobal, home: const Scaffold()));
    HttpClient.onSancionActiva = mostrarDialogoSancionActiva;
    addTearDown(() => HttpClient.onSancionActiva = null);

    HttpClient.onSancionActiva!('Tu cuenta tiene una sanción activa');
    await tester.pumpAndSettle();
    expect(find.text('Tu cuenta tiene una sanción activa'), findsOneWidget);
    expect(find.text('Ver y apelar'), findsOneWidget);

    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();
    expect(find.text('Ver y apelar'), findsNothing);
  });
}
