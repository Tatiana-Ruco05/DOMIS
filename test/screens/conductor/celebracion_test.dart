import 'package:central_logistica_gv/screens/conductor/celebracion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Object? userId, String estado) => MaterialApp(
      home: Builder(
        builder: (c) => Scaffold(
          body: TextButton(
            onPressed: () => celebrarSiToca(c, userId: userId, estado: estado, nombre: 'Luis Perez'),
            child: const Text('go'),
          ),
        ),
      ),
    );

void main() {
  test('cuándo celebrar', () {
    expect(celebracionQueToca(estado: 'pendiente', ultimoVisto: null, registroVisto: false), Celebracion.registro);
    expect(celebracionQueToca(estado: 'pendiente', ultimoVisto: 'pendiente', registroVisto: true), isNull);
    expect(celebracionQueToca(estado: 'aprobado', ultimoVisto: 'pendiente', registroVisto: true), Celebracion.aprobada);
    // Ya aprobado que actualiza la app: no celebra.
    expect(celebracionQueToca(estado: 'aprobado', ultimoVisto: null, registroVisto: false), isNull);
    expect(celebracionQueToca(estado: 'aprobado', ultimoVisto: 'aprobado', registroVisto: true), isNull);
  });

  testWidgets('registro: confeti y mensaje una sola vez', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.pumpWidget(_app(5, 'pendiente'));
    await t.tap(find.text('go'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('¡Registro completo, Luis!'), findsOneWidget);
    expect(find.byKey(const Key('confeti')), findsOneWidget);
    await t.tap(find.text('Entendido'));
    await t.pumpAndSettle();
    await t.tap(find.text('go'));
    await t.pumpAndSettle();
    expect(find.text('¡Registro completo, Luis!'), findsNothing);
  });

  testWidgets('aprobada tras verla pendiente; sin animaciones no hay confeti', (t) async {
    SharedPreferences.setMockInitialValues({'celebra_registro_5': true, 'celebra_estado_5': 'pendiente'});
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await t.pumpWidget(_app(5, 'aprobado'));
    await t.tap(find.text('go'));
    await t.pumpAndSettle();
    expect(find.text('¡Bienvenido a Central GV!'), findsOneWidget);
    expect(find.byKey(const Key('confeti')), findsNothing);
  });
}
