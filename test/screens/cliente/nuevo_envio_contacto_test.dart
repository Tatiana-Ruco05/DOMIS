import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:central_logistica_gv/screens/cliente/nuevo_envio_screen.dart';
import 'package:central_logistica_gv/screens/cliente/rastreo_screen.dart';

import '../../helpers/fake_api.dart';

/// Tarjeta "Contacto de emergencia" dentro de Nuevo envío.
void _prefsConRuta() {
  SharedPreferences.setMockInitialValues({
    'nuevo_envio_origen': 'Origen actual',
    'nuevo_envio_origen_ll': '6.20,-75.50',
    'nuevo_envio_destino': 'Destino actual',
    'nuevo_envio_destino_ll': '6.30,-75.60',
  });
}

Future<void> _pump(WidgetTester tester) async {
  pantallaAlta(tester);
  await tester.pumpWidget(const MaterialApp(home: NuevoEnvioScreen(mostrarMapa: false)));
  await avanzar(tester);
}

Map<String, dynamic> _perfil({String nombre = '', String telefono = ''}) => {
      'contactoEmergenciaNombre': nombre,
      'contactoEmergenciaTelefono': telefono,
    };

Future<void> _publicar(WidgetTester tester) async {
  await tester.enterText(find.byKey(const Key('campo_precio')), '50000');
  await tester.pump();
  await tester.ensureVisible(find.byKey(const Key('tipo_carga_cajas_paquetes')));
  await tester.tap(find.byKey(const Key('tipo_carga_cajas_paquetes')));
  await tester.pump();
  await tester.ensureVisible(find.byKey(const Key('btn_solicitar')));
  await tester.tap(find.byKey(const Key('btn_solicitar')));
  await avanzar(tester, 2);
}

void main() {
  testWidgets('sin contacto en el perfil, la tarjeta se ve y el botón dice Guardar y publicar', (tester) async {
    await conApiFalsa((req) {
      if (req.url.path == '/api/users/profile') return jsonResp(_perfil());
      return jsonResp({'data': []});
    }, () async {
      _prefsConRuta();
      await _pump(tester);
      expect(find.text('Contacto de emergencia'), findsOneWidget);
      expect(find.text('Guardar y publicar envío'), findsOneWidget);
    });
  });

  testWidgets('con contacto en el perfil, la tarjeta no aparece', (tester) async {
    await conApiFalsa((req) {
      if (req.url.path == '/api/users/profile') return jsonResp(_perfil(nombre: 'Ana', telefono: '3001112233'));
      return jsonResp({'data': []});
    }, () async {
      _prefsConRuta();
      await _pump(tester);
      expect(find.text('Contacto de emergencia'), findsNothing);
      expect(find.text('Solicitar viaje'), findsOneWidget);
    });
  });

  testWidgets('guardar y publicar: primero el PUT del perfil y luego el viaje', (tester) async {
    final log = <http.Request>[];
    await conApiFalsa((req) {
      if (req.url.path == '/api/users/profile') return jsonResp(req.method == 'PUT' ? {'ok': true} : _perfil());
      if (req.method == 'POST' && req.url.path == '/api/trips/request') {
        return jsonResp({'id': '90', 'estado': 'buscando_conductor'});
      }
      if (req.url.path == '/api/trips/active') return errorResp(404, 'Sin viaje');
      return jsonResp({'data': []});
    }, () async {
      _prefsConRuta();
      await _pump(tester);
      await tester.enterText(find.byKey(const Key('campo_emergencia_nombre')), 'Ana Gómez');
      await tester.enterText(find.byKey(const Key('campo_emergencia_telefono')), '3001112233');
      await _publicar(tester);
      expect(find.byType(RastreoScreen), findsOneWidget);
    }, log: log);

    final put = log.indexWhere((r) => r.method == 'PUT' && r.url.path == '/api/users/profile');
    final post = log.indexWhere((r) => r.method == 'POST' && r.url.path == '/api/trips/request');
    expect(put, greaterThanOrEqualTo(0));
    expect(post, greaterThan(put));
  });

  testWidgets('si el guardado falla, muestra el error, conserva lo escrito y no publica', (tester) async {
    final log = <http.Request>[];
    await conApiFalsa((req) {
      if (req.url.path == '/api/users/profile') {
        return req.method == 'PUT' ? errorResp(422, 'Teléfono inválido en el servidor') : jsonResp(_perfil());
      }
      return jsonResp({'data': []});
    }, () async {
      _prefsConRuta();
      await _pump(tester);
      await tester.enterText(find.byKey(const Key('campo_emergencia_nombre')), 'Ana Gómez');
      await tester.enterText(find.byKey(const Key('campo_emergencia_telefono')), '3001112233');
      await _publicar(tester);
      expect(find.text('Teléfono inválido en el servidor'), findsOneWidget);
      expect(find.text('Ana Gómez'), findsOneWidget);
      expect(find.text('3001112233'), findsOneWidget);
    }, log: log);

    expect(log.any((r) => r.method == 'POST' && r.url.path == '/api/trips/request'), isFalse);
  });

  testWidgets('un 422 SIN_CONTACTO_EMERGENCIA hace aparecer la tarjeta', (tester) async {
    await conApiFalsa((req) {
      if (req.method == 'POST' && req.url.path == '/api/trips/request') {
        return errorResp(422, 'Falta el contacto', 'SIN_CONTACTO_EMERGENCIA');
      }
      return jsonResp({'data': []});
    }, () async {
      _prefsConRuta();
      await _pump(tester);
      expect(find.text('Contacto de emergencia'), findsNothing);
      await _publicar(tester);
      expect(find.text('Contacto de emergencia'), findsOneWidget);
    });
  });
}
