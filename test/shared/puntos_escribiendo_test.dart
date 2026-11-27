import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:central_logistica_gv/screens/shared/puntos_escribiendo.dart';

void main() {
  testWidgets('muestra quién está escribiendo', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: PuntosEscribiendo(nombre: 'Ana'))));
    expect(find.text('Ana está escribiendo'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
