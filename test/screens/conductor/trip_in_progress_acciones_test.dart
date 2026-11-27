import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:central_logistica_gv/core/modo_domicilios.dart';
import 'package:central_logistica_gv/models/trip.dart';
import 'package:central_logistica_gv/screens/conductor/esperando_confirmacion_cliente.dart';
import 'package:central_logistica_gv/screens/conductor/trip_in_progress_screen.dart';

import '../../helpers/fake_api.dart';

/// Pantalla del conductor durante el viaje: un solo mapa con un panel por
/// estado y la acción principal que corresponde a cada transición del backend
/// (confirm-arrival, confirm-pickup, start-trip, complete).
void main() {
  http.Response backend(http.Request req) {
    final p = req.url.path;
    if (p.endsWith('/confirm-arrival')) return jsonResp({'id': '5', 'estado': 'conductor_en_camino'});
    if (p.endsWith('/confirm-pickup')) return jsonResp({'id': '5', 'estado': 'conductor_llegada'});
    if (p.endsWith('/start-trip')) return jsonResp({'id': '5', 'estado': 'en_curso'});
    if (p == '/api/config/cliente') return jsonResp({'radioCierreKm': 1, 'confirmacionTimeoutMin': 15});
    // El sondeo de respaldo (_sincronizarConServidor, cada 20 s) llama a este
    // mismo endpoint mientras el viaje sigue en curso; sin este caso, las
    // pruebas con varios reintentos superan los 20 s de tiempo virtual y
    // Trip.fromJson truena con un {} sin id.
    if (req.method == 'GET' && p == '/api/trips/5') return jsonResp({'id': '5', 'estado': 'en_curso'});
    return jsonResp({});
  }

  Trip viaje(String estado) => Trip.fromJson({
        'id': '5',
        'estado': estado,
        'origen': {'direccion': 'Parque Caldas, Calle 5 # 6-00', 'lat': 2.44188, 'lng': -76.60631},
        'destino': {'direccion': 'Centro Comercial Campanario', 'lat': 2.46129, 'lng': -76.5915},
        'cliente': {'id': 2, 'nombre': 'Ana Pérez', 'telefono': '3001110001', 'calificacion': 4.5},
        'carga': 'Muebles',
        'precioFinal': 17000,
      });

  void pantalla(WidgetTester tester) {
    tester.view.physicalSize = const Size(1440, 3200);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
  }

  Future<void> abrir(WidgetTester tester, String estado) async {
    await tester.pumpWidget(MaterialApp(home: TripInProgressScreen(trip: viaje(estado))));
    await avanzar(tester, 1);
  }

  Future<void> cerrar(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
  }

  ElevatedButton botonPrincipal(WidgetTester tester, String texto) =>
      tester.widget<ElevatedButton>(find.ancestor(of: find.text(texto), matching: find.byType(ElevatedButton)));

  testWidgets('aceptado: un solo mapa, datos del viaje y "Voy en camino al origen" llama a confirm-arrival', (tester) async {
    pantalla(tester);
    final log = <http.Request>[];
    await conApiFalsa(backend, () async {
      await abrir(tester, 'aceptado');

      expect(find.byType(FlutterMap), findsOneWidget);
      expect(find.text('Conduce al punto de recogida'), findsOneWidget);
      expect(find.text('Ana Pérez'), findsOneWidget);
      expect(find.text('4.5'), findsOneWidget);
      // Dirección corta: calle en negrita y barrio debajo (calleYBarrio).
      expect(find.text('Parque Caldas'), findsOneWidget);
      expect(find.text('Calle 5 # 6-00'), findsOneWidget);
      expect(find.text('Centro Comercial Campanario'), findsOneWidget);
      expect(find.text(r'$17.000'), findsOneWidget);
      expect(find.text('Muebles'), findsOneWidget);
      // Indicador de pasos en vez del chip de estado.
      // ('Entrega' también rotula la fila de ruta "Recoge / Entrega".)
      for (final paso in ['Recogida', 'En camino', 'Entrega']) {
        expect(find.text(paso), findsWidgets, reason: paso);
      }
      // Sin GPS en el test: se dice claramente.
      expect(find.text('Buscando señal GPS…'), findsOneWidget);
      expect(botonPrincipal(tester, 'Voy en camino al origen').onPressed, isNotNull);

      await tester.tap(find.text('Voy en camino al origen'));
      await avanzar(tester, 1);

      expect(log.where((r) => r.method == 'POST' && r.url.path == '/api/trips/5/confirm-arrival'), hasLength(1));
      // Pasa al siguiente estado con su propia acción.
      expect(find.text('En camino al origen'), findsOneWidget);
      expect(find.text('Llegué al origen'), findsOneWidget);
      expect(find.text('Voy en camino al origen'), findsNothing);
      await cerrar(tester);
    }, log: log);
  });

  testWidgets('conductor_en_camino sin GPS: se avisa que el servidor comprobará la ubicación y "Llegué al origen" llama a confirm-pickup', (tester) async {
    pantalla(tester);
    final log = <http.Request>[];
    await conApiFalsa(backend, () async {
      await abrir(tester, 'conductor_en_camino');

      expect(find.textContaining('Sin señal GPS todavía'), findsOneWidget);
      expect(botonPrincipal(tester, 'Llegué al origen').onPressed, isNotNull);

      await tester.tap(find.text('Llegué al origen'));
      await avanzar(tester, 1);

      expect(log.where((r) => r.method == 'POST' && r.url.path == '/api/trips/5/confirm-pickup'), hasLength(1));
      expect(find.text('Estás en el origen'), findsOneWidget);
      expect(find.text('Iniciar pedido'), findsOneWidget);
      await cerrar(tester);
    }, log: log);
  });

  testWidgets('conductor_llegada: sin foto de la carga "Iniciar viaje" queda deshabilitado y no llama a start-trip', (tester) async {
    pantalla(tester);
    final log = <http.Request>[];
    await conApiFalsa(backend, () async {
      await abrir(tester, 'conductor_llegada');

      expect(find.text('Foto del pedido'), findsOneWidget);
      expect(botonPrincipal(tester, 'Iniciar pedido').onPressed, isNull);
      await tester.tap(find.text('Iniciar pedido'));
      await avanzar(tester, 1);

      expect(log.where((r) => r.method == 'POST' && r.url.path == '/api/trips/5/start-trip'), isEmpty);
      expect(find.text('Estás en el origen'), findsOneWidget);
      await cerrar(tester);
    }, log: log);
  });

  testWidgets('en_curso lejos del destino: navegar al destino, sin foto de entrega ni finalizar', (tester) async {
    pantalla(tester);
    await conApiFalsa(backend, () async {
      await abrir(tester, 'en_curso');

      expect(find.text('Pedido en curso'), findsWidgets);
      expect(find.text('Navegar al destino'), findsOneWidget);
      // Sin GPS en el test: las tarjetas lo dicen.
      expect(find.text('Sin señal GPS'), findsNWidgets(2));
      expect(find.text('Entregar en'), findsOneWidget);
      expect(find.text('Tomar foto de entrega'), findsNothing);
      expect(find.text('Finalizar pedido'), findsNothing);
      expect(find.textContaining('se te pedirá una justificación'), findsNothing);
      await cerrar(tester);
    });
  });

  testWidgets('el error del backend al confirmar la llegada se muestra y el estado no cambia', (tester) async {
    pantalla(tester);
    await conApiFalsa((req) {
      if (req.url.path.endsWith('/confirm-pickup')) {
        return errorResp(422, 'No puedes marcar la recogida: estás a 3.20 km del punto de origen.', 'FUERA_DE_RANGO_ORIGEN');
      }
      return backend(req);
    }, () async {
      await abrir(tester, 'conductor_en_camino');
      await tester.tap(find.text('Llegué al origen'));
      await avanzar(tester, 1);

      expect(find.textContaining('3.20 km del punto de origen'), findsOneWidget);
      expect(find.text('Llegué al origen'), findsOneWidget);
      expect(find.text('Iniciar pedido'), findsOneWidget); // Llegué es opcional
      await cerrar(tester);
    });
  });

  testWidgets('pendiente_confirmacion: sin acción principal, sólo la espera del cliente', (tester) async {
    pantalla(tester);
    await conApiFalsa(backend, () async {
      await abrir(tester, 'pendiente_confirmacion');

      expect(find.byType(EsperandoConfirmacionCliente), findsOneWidget);
      expect(find.text('Esperando al cliente'), findsOneWidget);
      expect(find.byType(ElevatedButton), findsNothing);
      expect(find.text('Finalizar pedido'), findsNothing);
      await cerrar(tester);
    });
  });

  testWidgets('la barra inferior tiene Chat, SOS y "Más"; sin Llamar: el resto de acciones van en la hoja', (tester) async {
    pantalla(tester);
    await conApiFalsa(backend, () async {
      await abrir(tester, 'aceptado');
      for (final etiqueta in [kModoDomicilios ? 'Radio' : 'Chat', 'SOS', 'Más']) {
        expect(find.text(etiqueta), findsOneWidget, reason: etiqueta);
      }
      expect(find.text('Llamar'), findsNothing);
      expect(find.text('Detalle'), findsNothing);
      expect(find.text('Reportar'), findsNothing);
      expect(find.text('Cancelar'), findsNothing);
      // Antes de llegar al origen, SOS en gris: todavía no sirve.
      final sos = tester.widget<Icon>(find.byIcon(Icons.emergency_outlined));
      expect(sos.color, isNot(const Color(0xFFDC2626)));
      await tester.tap(find.text('SOS'));
      await avanzar(tester, 1);
      expect(find.byType(AlertDialog), findsNothing);

      await tester.tap(find.byKey(const Key('btn_mas_acciones')));
      await avanzar(tester, 1);
      expect(find.text('Información del cliente'), findsOneWidget);
      // El servidor manda cliente.telefono = null al conductor: sin "Llamar".
      expect(find.byKey(const Key('accion_llamar')), findsNothing);
      expect(find.text('Reportar un problema'), findsOneWidget);
      expect(find.byKey(const Key('accion_cancelar')), findsOneWidget);
      expect(find.byKey(const Key('accion_solicitar_cancelacion')), findsNothing);

      await tester.tap(find.byKey(const Key('accion_detalle_cliente')));
      await avanzar(tester, 1);
      expect(find.text('Información del cliente'), findsOneWidget); // título del diálogo
      expect(find.text('Ana Pérez'), findsWidgets);
      expect(find.text('3001110001'), findsNothing);
      await cerrar(tester);
    });
  });

  testWidgets('ya en el origen, SOS está en rojo y funciona', (tester) async {
    pantalla(tester);
    await conApiFalsa(backend, () async {
      await abrir(tester, 'conductor_llegada');
      final sos = tester.widget<Icon>(find.byIcon(Icons.emergency_outlined));
      expect(sos.color, const Color(0xFFDC2626));
      await cerrar(tester);
    });
  });

  testWidgets('en curso la hoja "Más" ofrece solicitar la cancelación (requiere aprobación)', (tester) async {
    pantalla(tester);
    await conApiFalsa(backend, () async {
      await abrir(tester, 'en_curso');
      await tester.tap(find.byKey(const Key('btn_mas_acciones')));
      await avanzar(tester, 1);
      expect(find.byKey(const Key('accion_solicitar_cancelacion')), findsOneWidget);
      expect(find.byKey(const Key('accion_cancelar')), findsNothing);
      await cerrar(tester);
    });
  });

  // El conductor de estas pruebas nunca tiene GPS (no hay plataforma real de
  // Geolocator): el backend siempre exige justificación ANTES del PIN, y
  // como `pedirJustificacion` nunca se apaga, cada intento de /complete pide
  // primero la justificación otra vez y, si ya toca, también el PIN, antes
  // de volver a llamar al backend.
  Future<void> cierreFueraDelDestino(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('btn_mas_acciones')));
    await avanzar(tester, 1);
    await tester.tap(find.byKey(const Key('accion_cierre_fuera')));
    await avanzar(tester, 1);
  }

  Future<void> justificar(WidgetTester tester) async {
    expect(find.text('Justificación de cierre'), findsOneWidget);
    await tester.enterText(
      find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)),
      'Motivo suficientemente largo',
    );
    await avanzar(tester, 1);
    await tester.tap(find.text('Continuar'));
    await avanzar(tester, 1);
  }

  Future<void> ingresarPin(WidgetTester tester, String pin) async {
    expect(find.text('PIN de entrega'), findsOneWidget);
    await tester.enterText(
      find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)),
      pin,
    );
    await avanzar(tester, 1);
    await tester.tap(find.text('Continuar'));
    await avanzar(tester, 1);
  }

  testWidgets('cerca del destino el backend pide el PIN que sólo tiene el cliente; se reintenta con el PIN y se completa', (tester) async {
    pantalla(tester);
    final log = <http.Request>[];
    await conApiFalsa((req) {
      if (req.url.path.endsWith('/complete')) {
        final pin = (jsonDecode(req.body) as Map<String, dynamic>)['pin'];
        if (pin != '1234') {
          return errorResp(422, 'Ingresa el PIN de 4 dígitos que ve el cliente.',
              pin == null ? 'PIN_REQUERIDO' : 'PIN_INCORRECTO');
        }
        return jsonResp({'id': '5', 'estado': 'pendiente_confirmacion'});
      }
      return backend(req);
    }, () async {
      await abrir(tester, 'en_curso');

      // Lejos del destino el cierre sale por "Más → No puedo entregar en el destino".
      await cierreFueraDelDestino(tester);
      expect(find.text('Finalizar entrega'), findsOneWidget);
      await tester.tap(find.text('Sin foto'));
      // Sin plataforma de Geolocator real, getCurrentPosition() no falla al
      // instante: espera todo su timeLimit (8 s) antes de continuar sin
      // ubicación.
      await avanzar(tester, 9);
      await tester.tap(find.text('Cerrar con justificación')); // aviso nuevo: cierre lejos queda en revisión
      await avanzar(tester, 1);

      await justificar(tester); // intento 1: sin pin -> PIN_REQUERIDO
      await justificar(tester); // intento 2: pide justificación otra vez, luego el PIN
      expect(find.textContaining('El PIN no coincide'), findsNothing);
      await ingresarPin(tester, '1234'); // intento 2: pin correcto -> éxito

      final completes = log.where((r) => r.method == 'POST' && r.url.path == '/api/trips/5/complete').toList();
      expect(completes, hasLength(2));
      expect(jsonDecode(completes.first.body)['pin'], isNull);
      expect(jsonDecode(completes.last.body)['pin'], '1234');

      expect(find.descendant(of: find.byType(AlertDialog), matching: find.text('Esperando confirmación')), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await cerrar(tester);
    }, log: log);
  });

  testWidgets('el PIN incorrecto se avisa en el propio diálogo antes de reintentar', (tester) async {
    pantalla(tester);
    final log = <http.Request>[];
    await conApiFalsa((req) {
      if (req.url.path.endsWith('/complete')) {
        final pin = (jsonDecode(req.body) as Map<String, dynamic>)['pin'];
        if (pin != '1234') {
          return errorResp(422, 'El PIN no coincide.', pin == null ? 'PIN_REQUERIDO' : 'PIN_INCORRECTO');
        }
        return jsonResp({'id': '5', 'estado': 'pendiente_confirmacion'});
      }
      return backend(req);
    }, () async {
      await abrir(tester, 'en_curso');
      await cierreFueraDelDestino(tester);
      await tester.tap(find.text('Sin foto'));
      await avanzar(tester, 9);
      await tester.tap(find.text('Cerrar con justificación')); // aviso nuevo: cierre lejos queda en revisión
      await avanzar(tester, 1);

      await justificar(tester); // intento 1: sin pin -> PIN_REQUERIDO
      await justificar(tester); // intento 2: pide justificación, luego el PIN
      expect(find.textContaining('El PIN no coincide'), findsNothing);
      await ingresarPin(tester, '0000'); // intento 2: pin equivocado -> PIN_INCORRECTO
      await justificar(tester); // intento 3: pide justificación otra vez

      // El backend rechazó el PIN: el diálogo aclara que no coincidió.
      expect(find.text('PIN de entrega'), findsOneWidget);
      expect(find.textContaining('El PIN no coincide'), findsOneWidget);
      await ingresarPin(tester, '1234'); // intento 3: pin correcto -> éxito

      final completes = log.where((r) => r.method == 'POST' && r.url.path == '/api/trips/5/complete').toList();
      expect(completes, hasLength(3));
      expect(jsonDecode(completes[0].body)['pin'], isNull);
      expect(jsonDecode(completes[1].body)['pin'], '0000');
      expect(jsonDecode(completes[2].body)['pin'], '1234');

      expect(find.descendant(of: find.byType(AlertDialog), matching: find.text('Esperando confirmación')), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await cerrar(tester);
    }, log: log);
  });

  testWidgets('la barra inferior respeta el área segura del sistema', (tester) async {
    pantalla(tester);
    tester.view.padding = const FakeViewPadding(bottom: 120);
    await conApiFalsa(backend, () async {
      await abrir(tester, 'aceptado');
      final sos = tester.getBottomLeft(find.text('SOS'));
      final alto = tester.view.physicalSize.height / tester.view.devicePixelRatio;
      // 120 px físicos = 40 dp de barra del sistema: el texto queda por encima.
      expect(sos.dy, lessThanOrEqualTo(alto - 40));
      await cerrar(tester);
    });
  });
}
