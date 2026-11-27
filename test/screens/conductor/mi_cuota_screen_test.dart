import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:central_logistica_gv/screens/conductor/mi_cuota_screen.dart';

import '../../helpers/fake_api.dart';

/// Central GV: pantalla "Mi cuota" (GET /api/drivers/mi-cuota).
void main() {
  Map<String, dynamic> cuota({bool pagada = false, Map<String, dynamic>? comprobante}) => {
        'modo': 'diario',
        'valor': 10000,
        'periodo': '26 de noviembre de 2026',
        'pagada': pagada,
        'pagadoAt': pagada ? '2026-11-26T14:05:00.000Z' : null,
        'metodo': pagada ? 'comprobante' : null,
        'comprobante': comprobante,
        'pagarA': {'nequiNumero': '3001234567', 'nequiNombre': 'Central GV'},
      };

  Future<void> abrir(WidgetTester tester, Map<String, dynamic> respuesta) async {
    pantallaAlta(tester);
    await conApiFalsa((http.Request r) {
      if (r.url.path == '/api/drivers/mi-cuota') return jsonResp(respuesta);
      return jsonResp({});
    }, () async {
      await tester.pumpWidget(const MaterialApp(home: MiCuotaScreen()));
      await avanzar(tester, 1);
    });
  }

  Future<void> cerrar(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  }

  testWidgets('sin pagar: muestra el Nequi de la central y el botón de subir', (tester) async {
    await abrir(tester, cuota());
    expect(find.text('Cuota del día pendiente'), findsOneWidget);
    expect(find.text('3001234567'), findsOneWidget);
    expect(find.text('A nombre de Central GV'), findsOneWidget);
    expect(find.text('Subir comprobante'), findsOneWidget);
    await cerrar(tester);
  });

  testWidgets('comprobante en revisión: no deja subir otro', (tester) async {
    await abrir(tester, cuota(comprobante: {'id': 1, 'estado': 'pendiente', 'subidoAt': '2026-11-26T14:00:00.000Z'}));
    expect(find.text('Comprobante en revisión'), findsOneWidget);
    expect(find.text('Subir comprobante'), findsNothing);
    await cerrar(tester);
  });

  testWidgets('rechazado: muestra el motivo y deja subir otro', (tester) async {
    await abrir(tester, cuota(comprobante: {'id': 1, 'estado': 'rechazado', 'motivoRechazo': 'El valor no coincide'}));
    expect(find.text('Tu comprobante fue rechazado'), findsOneWidget);
    expect(find.text('Motivo: El valor no coincide'), findsOneWidget);
    expect(find.text('Subir otro comprobante'), findsOneWidget);
    await cerrar(tester);
  });

  testWidgets('pagada: cuota al día sin botón', (tester) async {
    await abrir(tester, cuota(pagada: true));
    expect(find.text('Cuota al día'), findsOneWidget);
    expect(find.text('Subir comprobante'), findsNothing);
    expect(find.text('3001234567'), findsNothing);
    await cerrar(tester);
  });

  testWidgets('Pro: la cuota no aplica y no se pide pago', (tester) async {
    await abrir(tester, {'aplica': false});
    expect(find.textContaining('no cobra cuota'), findsOneWidget);
    expect(find.text('Subir comprobante'), findsNothing);
    await cerrar(tester);
  });

  testWidgets('semanal: muestra cuota de la semana', (tester) async {
    await abrir(tester, {...cuota(), 'modo': 'semanal'});
    expect(find.text('Cuota de la semana'), findsOneWidget);
    await cerrar(tester);
  });
}
