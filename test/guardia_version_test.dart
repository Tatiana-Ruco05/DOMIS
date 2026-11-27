import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:central_logistica_gv/screens/shared/guardia_version.dart';

Widget _app({required int actual, required Future<int> Function() minima, Future<void> Function()? actualizar}) => MaterialApp(
      builder: (c, child) => GuardiaVersion(
        versionActual: () async => actual,
        versionMinima: minima,
        actualizar: actualizar ?? () async {},
        ofrecerActualizacion: () async {},
        child: child!,
      ),
      home: const Scaffold(body: Text('inicio')),
    );

void main() {
  test('versionObsoleta', () {
    expect(versionObsoleta(100, 0), isFalse);
    expect(versionObsoleta(100, 100), isFalse);
    expect(versionObsoleta(99, 100), isTrue);
  });

  testWidgets('bloquea si la versión es menor y llama a actualizar', (t) async {
    var llamado = false;
    await t.pumpWidget(_app(actual: 5, minima: () async => 10, actualizar: () async => llamado = true));
    await t.pump();
    expect(find.text('Hay una nueva versión de Central GV'), findsOneWidget);
    await t.tap(find.text('Actualizar'));
    expect(llamado, isTrue);
  });

  testWidgets('no bloquea si la versión alcanza o si falla la consulta', (t) async {
    await t.pumpWidget(_app(actual: 10, minima: () async => 10));
    await t.pump();
    expect(find.text('Actualizar'), findsNothing);
    await t.pumpWidget(_app(actual: 1, minima: () async => throw Exception('sin red')));
    await t.pump();
    expect(find.text('Actualizar'), findsNothing);
    expect(find.text('inicio'), findsOneWidget);
  });
}
