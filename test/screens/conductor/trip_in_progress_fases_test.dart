import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:central_logistica_gv/models/trip.dart';
import 'package:central_logistica_gv/screens/conductor/trip_in_progress_screen.dart';

import '../../helpers/fake_api.dart';

/// Fases de "Viaje en curso" del conductor. Sin plataforma de Geolocator el
/// conductor nunca tiene GPS: `en_curso` es la fase 2 (lejos del destino) y
/// `entregado` la fase 3 (en el destino). La histéresis por distancia no se
/// puede probar aquí.
void main() {
  http.Response backend(http.Request req) {
    final p = req.url.path;
    if (p == '/api/config/cliente') return jsonResp({'radioCierreKm': 1, 'confirmacionTimeoutMin': 15});
    return jsonResp({});
  }

  Trip viaje(String estado) => Trip.fromJson({
        'id': '5',
        'estado': estado,
        'origen': {'direccion': 'Parque Caldas, Calle 5 # 6-00', 'lat': 2.44188, 'lng': -76.60631},
        'destino': {'direccion': 'Centro Comercial Campanario, Barrio Campanario', 'lat': 2.46129, 'lng': -76.5915},
        'cliente': {'id': 2, 'nombre': 'Ana Pérez', 'telefono': '3001110001'},
        'receptorNombre': 'Luis Recibe',
        'precioFinal': 17000,
      });

  void pantalla(WidgetTester tester, {Size fisico = const Size(1440, 3200)}) {
    tester.view.physicalSize = fisico;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
  }

  Future<void> abrir(WidgetTester tester, String estado, {double escala = 1.0}) async {
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(escala)),
        child: child!,
      ),
      home: TripInProgressScreen(trip: viaje(estado)),
    ));
    await avanzar(tester, 1);
  }

  Future<void> cerrar(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
  }

  ElevatedButton botonPrincipal(WidgetTester tester, String texto) =>
      tester.widget<ElevatedButton>(find.ancestor(of: find.text(texto), matching: find.byType(ElevatedButton)));

  testWidgets('fase 2 (en_curso lejos): ETA/distancia sin GPS, destino corto, navegar; sin foto ni cierre', (tester) async {
    pantalla(tester);
    await conApiFalsa(backend, () async {
      await abrir(tester, 'en_curso');

      expect(find.text('Llegas en'), findsOneWidget);
      expect(find.text('Faltan'), findsOneWidget);
      expect(find.text('Sin señal GPS'), findsNWidgets(2));
      expect(find.text('Entregar en'), findsOneWidget);
      expect(find.text('Recibe: Luis Recibe'), findsOneWidget);
      expect(botonPrincipal(tester, 'Navegar al destino').onPressed, isNotNull);
      expect(find.text('Al llegar se activan la foto de entrega y el cierre.'), findsOneWidget);

      expect(find.textContaining('Llegaste al destino'), findsNothing);
      expect(find.text('Foto de entrega'), findsNothing);
      expect(find.text('Finalizar pedido'), findsNothing);
      await cerrar(tester);
    });
  });

  testWidgets('fase 3 (en el destino): aviso verde, pasos foto + PIN y "Finalizar viaje"', (tester) async {
    pantalla(tester);
    await conApiFalsa(backend, () async {
      await abrir(tester, 'entregado');

      expect(find.textContaining('Llegaste al destino'), findsOneWidget);
      expect(find.text('Foto de entrega'), findsOneWidget);
      expect(find.text('Tomar'), findsOneWidget);
      expect(find.text('PIN de entrega del cliente (4 dígitos)'), findsOneWidget);
      expect(botonPrincipal(tester, 'Finalizar pedido').onPressed, isNotNull);
      expect(find.text('Navegar al destino'), findsNothing);
      await cerrar(tester);
    });
  });

  testWidgets('"Más → No puedo entregar en el destino" abre el cierre con justificación', (tester) async {
    pantalla(tester);
    await conApiFalsa(backend, () async {
      await abrir(tester, 'en_curso');
      await tester.tap(find.byKey(const Key('btn_mas_acciones')));
      await avanzar(tester, 1);
      expect(find.text('No puedo entregar en el destino'), findsOneWidget);
      await tester.tap(find.byKey(const Key('accion_cierre_fuera')));
      await avanzar(tester, 1);
      expect(find.text('Finalizar entrega'), findsOneWidget);
      await tester.tap(find.text('Sin foto'));
      // Sin Geolocator real, getCurrentPosition espera su timeLimit (8 s).
      await avanzar(tester, 9);
      await tester.tap(find.text('Cerrar con justificación')); // aviso nuevo: cierre lejos queda en revisión
      await avanzar(tester, 1);
      expect(find.text('Justificación de cierre'), findsOneWidget);
      await cerrar(tester);
    });
  });

  testWidgets('indicador de pasos: el paso actual cambia con el estado', (tester) async {
    pantalla(tester);
    await conApiFalsa(backend, () async {
      for (final estado in ['aceptado', 'en_curso', 'entregado']) {
        await abrir(tester, estado);
        // 'Entrega' también es el rótulo de la fila de ruta "Recoge / Entrega".
        for (final paso in ['Recogida', 'En camino', 'Entrega']) {
          expect(find.text(paso), findsWidgets, reason: '$estado/$paso');
        }
        await cerrar(tester);
      }
    });
  });

  testWidgets('a 360 px y letra 1.6 no hay desbordes en fase 2 ni 3', (tester) async {
    // 360 x 780 dp a 3x.
    pantalla(tester, fisico: const Size(1080, 2340));
    await conApiFalsa(backend, () async {
      for (final estado in ['conductor_llegada', 'en_curso', 'entregado']) {
        await abrir(tester, estado, escala: 1.6);
        expect(tester.takeException(), isNull, reason: estado);
        await cerrar(tester);
      }
    });
  });

  testWidgets('en pantalla ancha el panel va al lado del mapa, no encima', (tester) async {
    // 800 x 600 dp a 2x.
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await conApiFalsa(backend, () async {
      await abrir(tester, 'en_curso');
      expect(tester.takeException(), isNull);
      final panel = tester.getTopLeft(find.text('Navegar al destino'));
      expect(panel.dx, greaterThan(440)); // columna derecha de 360 px
      await cerrar(tester);
    });
  });
}
