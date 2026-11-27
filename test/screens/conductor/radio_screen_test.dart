import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:central_logistica_gv/screens/conductor/radio_screen.dart';

import '../../helpers/fake_api.dart';

/// Central GV: radio de voz del domi (GET /api/radio/mis-canales y mensajes).
void main() {
  Map<String, dynamic> canalPedido(int id) => {
        'id': 'pedido-$id',
        'tipo': 'pedido',
        'nombre': '#$id · Luis',
        'pedidoId': id,
        'estado': 'en_curso',
        'domis': [],
      };

  Map<String, dynamic> nota(int id, String tipo, String nombre) => {
        'id': id,
        'canal': 'pedido-12',
        'emisor': {'tipo': tipo, 'id': 1, 'nombre': nombre},
        'audioUrl': 'https://r2.test/nota$id.m4a',
        'duracion': 4.2,
        'createdAt': '2026-11-26T15:00:00.000Z',
      };

  Future<void> abrir(WidgetTester tester, http.Response Function(http.Request) backend, {String? canal}) async {
    pantallaAlta(tester);
    await conApiFalsa(backend, () async {
      await tester.pumpWidget(MaterialApp(home: RadioScreen(canalInicial: canal)));
      await avanzar(tester, 1);
    });
  }

  Future<void> cerrar(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  }

  testWidgets('sin pedido activo: no hay canales ni botón de hablar', (tester) async {
    await abrir(tester, (r) => r.url.path == '/api/radio/mis-canales' ? jsonResp([]) : jsonResp({}));
    expect(find.text('Sin canales abiertos'), findsOneWidget);
    expect(find.byKey(const Key('radio_hablar')), findsNothing);
    await cerrar(tester);
  });

  testWidgets('canal del pedido: muestra las notas de la central y del domi y el botón de hablar', (tester) async {
    await abrir(tester, (r) {
      if (r.url.path == '/api/radio/mis-canales') return jsonResp([canalPedido(12)]);
      if (r.url.path == '/api/radio/canales/pedido-12/mensajes') {
        return jsonResp([nota(1, 'operador', 'Ana'), nota(2, 'domi', 'Luis')]);
      }
      return jsonResp({});
    }, canal: 'pedido-12');
    expect(find.text('Central · Ana'), findsOneWidget);
    expect(find.text('Luis'), findsOneWidget);
    expect(find.byKey(const Key('radio_hablar')), findsOneWidget);
    expect(find.text('Mantén pulsado para hablar'), findsOneWidget);
    await cerrar(tester);
  });

  testWidgets('canal cerrado (410): avisa y quita el botón de hablar', (tester) async {
    await abrir(tester, (r) {
      if (r.url.path == '/api/radio/mis-canales') return jsonResp([canalPedido(12)]);
      return errorResp(410, 'El canal se cerró: el pedido ya no está activo');
    });
    expect(find.byKey(const Key('radio_cerrado')), findsOneWidget);
    expect(find.byKey(const Key('radio_hablar')), findsNothing);
    await cerrar(tester);
  });
}
