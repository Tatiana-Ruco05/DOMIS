import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:central_logistica_gv/screens/conductor/solicitudes_disponibles_section.dart';
import 'package:central_logistica_gv/services/solicitudes_disponibles_service.dart';

import '../../helpers/fake_api.dart';

/// "Ignorar" en la tarjeta: avisa al servidor y la tarjeta sale de la lista.
void main() {
  setUp(() => SolicitudesDisponiblesService.instance.reiniciarParaTest());
  tearDown(() => SolicitudesDisponiblesService.instance.reiniciarParaTest());

  testWidgets('Ignorar llama al endpoint y quita la tarjeta', (tester) async {
    final ignorados = <String>[];
    http.Response backend(http.Request req) {
      final p = req.url.path;
      if (req.method == 'POST' && p.endsWith('/ignorar')) {
        ignorados.add(p);
        return jsonResp({'ok': true});
      }
      if (p == '/api/trips/nearby') {
        if (ignorados.isNotEmpty) return jsonResp([]);
        return jsonResp([
          {
            'id': 7,
            'estado': 'buscando_conductor',
            'precioEstimado': 50000,
            'origen': {'direccion': 'Parque Caldas'},
            'destino': {'direccion': 'Terminal'},
            'createdAt': DateTime.now().toIso8601String(),
          }
        ]);
      }
      if (p == '/api/drivers/offers') return jsonResp([]);
      return jsonResp({});
    }

    await conApiFalsa(backend, () async {
      pantallaAlta(tester);
      SolicitudesDisponiblesService.instance.iniciar();
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: SolicitudesDisponiblesSection(online: true))),
      ));
      await avanzar(tester, 1);
      expect(find.byKey(const Key('solicitud_7')), findsOneWidget);

      await tester.tap(find.byKey(const Key('ignorar_solicitud')));
      await avanzar(tester, 1);

      expect(ignorados, ['/api/trips/7/ignorar']);
      expect(find.byKey(const Key('solicitud_7')), findsNothing);
      SolicitudesDisponiblesService.instance.detener();
      await tester.pumpWidget(const SizedBox());
      await avanzar(tester, 1);
    });
  });
}
