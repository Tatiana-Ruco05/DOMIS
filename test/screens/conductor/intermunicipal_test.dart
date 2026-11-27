import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:central_logistica_gv/core/modo_domicilios.dart';
import 'package:central_logistica_gv/screens/conductor/check_in_sheet.dart';
import 'package:central_logistica_gv/screens/conductor/settings_screen.dart';
import 'package:central_logistica_gv/services/config_cliente_service.dart';

import '../../helpers/fake_api.dart';

void main() {
  http.Response backend(bool activo, http.Request req) {
    final p = req.url.path;
    if (p == '/api/config/cliente') return jsonResp({'intermunicipal': {'activo': activo, 'regresoVacioPct': 30}});
    if (p == '/api/drivers/intermunicipal') return jsonResp({'aceptaIntermunicipal': false});
    return jsonResp({});
  }

  for (final activo in [true, false]) {
    testWidgets('interruptor intermunicipal ${activo ? "visible" : "oculto"} con activo=$activo', (tester) async {
      pantallaAlta(tester);
      ConfigClienteService.instance.reiniciarParaTest();
      await conApiFalsa((r) => backend(activo, r), () async {
        await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));
        await avanzar(tester, 1);
        // Aviso de depuración ya existente (ListTile dentro de TarjetaBlanca).
        while (tester.takeException() != null) {}
        // En modo domicilios (Central GV) no hay intermunicipal: siempre oculto.
        expect(find.text('Acepto pedidos intermunicipales'), activo && !kModoDomicilios ? findsOneWidget : findsNothing);
      });
    });
  }

  testWidgets('check-in: elegir un motivo llama al endpoint y cierra la hoja', (tester) async {
    pantallaAlta(tester);
    final llamadas = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (c) => TextButton(
          onPressed: () => mostrarCheckIn(c, viajeId: '7', enviar: (id, m) async => llamadas.add('$id:$m')),
          child: const Text('abrir'),
        ),
      ),
    ));
    await tester.tap(find.text('abrir'));
    await avanzar(tester, 1);
    expect(find.text('Trancón'), findsOneWidget);
    await tester.tap(find.byKey(const Key('check_in_falla')));
    await avanzar(tester, 1);
    expect(llamadas, ['7:falla']);
    expect(find.text('Falla mecánica'), findsNothing);
  });

  testWidgets('check-in: el error del servidor se muestra y la hoja sigue abierta', (tester) async {
    pantallaAlta(tester);
    await conApiFalsa((r) => errorResp(409, 'Ya respondiste esta alerta'), () async {
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (c) => TextButton(onPressed: () => mostrarCheckIn(c, viajeId: '7'), child: const Text('abrir')),
        ),
      ));
      await tester.tap(find.text('abrir'));
      await avanzar(tester, 1);
      await tester.tap(find.byKey(const Key('check_in_trancon')));
      await avanzar(tester, 1);
      expect(find.text('Ya respondiste esta alerta'), findsOneWidget);
    });
  });
}
