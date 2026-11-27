import 'package:central_logistica_gv/services/notificacion_local.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('decidirPrimerPlano', () {
    test('comunicado siempre en diálogo', () {
      expect(decidirPrimerPlano({'tipo': 'comunicado_gerencia', 'titulo': 'x'}, null), AccionPrimerPlano.dialogo);
      expect(decidirPrimerPlano({'tipo': 'comunicado_lider', 'titulo': 'x', 'viajeId': '5'}, '5'),
          AccionPrimerPlano.dialogo);
      // "¿Sigues interesado?" también se pregunta en diálogo (Sí, sigo / Ahora no).
      expect(decidirPrimerPlano({'tipo': 'sigues_interesado', 'titulo': 'x'}, null), AccionPrimerPlano.dialogo);
    });

    test('en la pantalla del viaje: sonido solo en lo importante', () {
      expect(decidirPrimerPlano({'tipo': 'oferta_nueva', 'viajeId': '5', 'titulo': 'x'}, '5'), AccionPrimerPlano.sonido);
      expect(decidirPrimerPlano({'tipo': 'viaje_estado', 'estado': 'llegada', 'viajeId': '5', 'titulo': 'x'}, '5'),
          AccionPrimerPlano.sonido);
      expect(
          decidirPrimerPlano(
              {'tipo': 'viaje_estado', 'estado': 'pendiente_confirmacion', 'viajeId': '5', 'titulo': 'x'}, '5'),
          AccionPrimerPlano.sonido);
      expect(decidirPrimerPlano({'tipo': 'viaje_estado', 'estado': 'en_curso', 'viajeId': '5', 'titulo': 'x'}, '5'),
          AccionPrimerPlano.nada);
    });

    test('en otra pantalla: aviso interno; sin título, nada', () {
      expect(decidirPrimerPlano({'tipo': 'viaje_estado', 'viajeId': '5', 'titulo': 'x'}, '9'), AccionPrimerPlano.banner);
      expect(decidirPrimerPlano({'tipo': 'viaje_estado', 'viajeId': '5', 'titulo': 'x'}, null), AccionPrimerPlano.banner);
      expect(decidirPrimerPlano({'tipo': 'viaje_estado', 'viajeId': '5'}, null), AccionPrimerPlano.nada);
      // Mensajes de chat: aviso salvo que ese mismo chat esté abierto.
      const ids = {
        'conversacion_mensaje': ['conversacionId', 'conversacionId:8'],
        'ticket_mensaje': ['ticketId', 'ticketId:8'],
        'emergencia_mensaje': ['alertaId', 'alertaId:8'],
        'chat_mensaje': ['viajeId', 'viajeId:8'],
      };
      ids.forEach((t, v) {
        final d = {'tipo': t, v[0]: '8', 'titulo': 'Te envió un mensaje'};
        expect(decidirPrimerPlano(d, null), AccionPrimerPlano.banner);
        expect(decidirPrimerPlano(d, null, 'otro:9'), AccionPrimerPlano.banner);
        expect(decidirPrimerPlano(d, '8', null), AccionPrimerPlano.banner);
        expect(decidirPrimerPlano(d, null, v[1]), AccionPrimerPlano.nada);
      });
    });
  });

  group('detallesAndroid', () {
    test('canal, tag, botones y texto largo', () {
      final d = detallesAndroid({
        'canal': 'ce_viaje',
        'tag': 'viaje_5',
        'titulo': 'Confirma tu entrega',
        'cuerpo': 'Tu carga llegó',
        'acciones': '[{"id":"confirmar","titulo":"Sí, confirmar"},{"id":"problema","titulo":"Tengo un problema"}]',
      });
      expect(d.channelId, 'ce_viaje');
      expect(d.tag, 'viaje_5');
      expect(d.icon, 'ic_stat_notify');
      expect(d.actions!.map((a) => a.id), ['confirmar', 'problema']);
      expect(d.actions!.first.showsUserInterface, isTrue);
      expect(d.styleInformation, isA<BigTextStyleInformation>());
      expect(d.visibility, NotificationVisibility.public);
    });

    test('PIN privado en la pantalla de bloqueo; "Ahora no" no abre la app', () {
      final d = detallesAndroid({
        'privado': '1',
        'acciones': '[{"id":"conectar","titulo":"Conectarme"},{"id":"ignorar","titulo":"Ahora no"}]',
      });
      expect(d.visibility, NotificationVisibility.private);
      expect(d.actions!.last.showsUserInterface, isFalse);
      expect(d.channelId, 'ce_cuenta');
    });

    test('acciones dañadas no rompen el aviso', () {
      expect(detallesAndroid({'acciones': 'no-json'}).actions, isEmpty);
    });
  });

  group('se ve bien a 320 px con letra 1.3', () {
    Future<void> montar(WidgetTester tester, Widget w) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        builder: (c, child) =>
            MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(1.3)), child: child!),
        home: Scaffold(body: Stack(children: [w])),
      ));
    }

    final largo = 'Tu conductor Juan Sebastián Rodríguez llegó al punto de recogida en la Carrera 9 con Calle 5 ' * 3;

    testWidgets('aviso interno', (tester) async {
      var vio = false;
      await montar(
          tester,
          AvisoInterno(
              titulo: 'Conductor en el punto de recogida, sal a recibirlo',
              cuerpo: largo,
              onVer: () => vio = true,
              onCerrar: () {}));
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Ver'));
      expect(vio, isTrue);
    });

    testWidgets('diálogo de comunicado', (tester) async {
      await montar(
          tester, DialogoComunicado(titulo: '📢 Comunicado importante de la gerencia para Popayán', cuerpo: largo * 4));
      expect(tester.takeException(), isNull);
      expect(find.text('Entendido'), findsOneWidget);
    });
  });

  testWidgets('TextoConEnlaces pinta la URL como enlace tocable', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: TextoConEnlaces('Actualiza en https://play.google.com/store/apps/details?id=x. Gracias')),
    ));
    final spans = <TextSpan>[];
    (tester.widget<RichText>(find.byType(RichText).first).text as TextSpan)
        .visitChildren((s) {
      if (s is TextSpan) spans.add(s);
      return true;
    });
    final enlace = spans.where((s) => s.recognizer != null).toList();
    expect(enlace.length, 1);
    expect(enlace.first.text, 'https://play.google.com/store/apps/details?id=x');
    expect(enlace.first.style?.decoration, TextDecoration.underline);
  });
}
