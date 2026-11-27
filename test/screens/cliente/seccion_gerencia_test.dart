import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:central_logistica_gv/screens/cliente/seccion_gerencia.dart';
import 'package:central_logistica_gv/screens/conductor/support_screen.dart' show ConversacionChatScreen;
import 'package:central_logistica_gv/services/api_client.dart';

import '../../helpers/fake_api.dart';

void main() {
  Future<void> montar(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'auth_token': 'tok'});
    await ApiClient.instance.init();
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SeccionGerencia())));
    await avanzar(tester);
  }

  testWidgets('muestra título, nota temporal y estado vacío', (tester) async {
    pantallaAlta(tester);
    await conApiFalsa((req) => jsonResp([]), () async {
      await montar(tester);
      expect(find.text('Gerencia'), findsOneWidget);
      expect(find.text('Temporal · esta opción está pendiente de validación'), findsOneWidget);
      expect(find.text('Cuando gerencia necesite hablar contigo, verás el mensaje aquí.'), findsOneWidget);
    });
  });

  testWidgets('tocar una conversación abre el chat', (tester) async {
    pantallaAlta(tester);
    await conApiFalsa((req) {
      if (req.url.path == '/api/conversations') {
        return jsonResp([
          {'id': 7, 'moderador': 'Ana Gerente', 'ultimoMensaje': 'Hola, te escribimos', 'noLeidos': 1},
        ]);
      }
      return jsonResp([]);
    }, () async {
      await montar(tester);
      expect(find.text('Hola, te escribimos'), findsOneWidget);
      await tester.tap(find.byKey(const Key('gerencia_conv_7')));
      await avanzar(tester);
      expect(find.byType(ConversacionChatScreen), findsOneWidget);
    });
  });

  testWidgets('si falla la carga muestra Reintentar', (tester) async {
    pantallaAlta(tester);
    await conApiFalsa((req) => errorResp(500, 'Error interno'), () async {
      await montar(tester);
      expect(find.text('Reintentar'), findsOneWidget);
    });
  });
}
