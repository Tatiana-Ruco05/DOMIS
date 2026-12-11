import 'package:central_logistica_gv/domismig/estado.dart';
import 'package:central_logistica_gv/domismig/formato.dart';
import 'package:central_logistica_gv/domismig/pantallas/ayuda_screen.dart';
import 'package:central_logistica_gv/domismig/pantallas/billetera_screen.dart';
import 'package:central_logistica_gv/domismig/pantallas/chat_screen.dart';
import 'package:central_logistica_gv/domismig/pantallas/configuraciones_screen.dart';
import 'package:central_logistica_gv/domismig/pantallas/historial_screen.dart';
import 'package:central_logistica_gv/domismig/pantallas/login_screen.dart';
import 'package:central_logistica_gv/domismig/pantallas/mapa_screen.dart';
import 'package:central_logistica_gv/domismig/pantallas/menu_lateral.dart';
import 'package:central_logistica_gv/domismig/pantallas/pedido_activo_screen.dart';
import 'package:central_logistica_gv/domismig/pantallas/perfil_screen.dart';
import 'package:central_logistica_gv/domismig/tema.dart';
import 'package:central_logistica_gv/domismig/widgets/comunes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Rediseño Domismic (2026-11-30): las pantallas se dibujan sin errores y el
/// menú tiene UN solo botón para activar o desactivar la cuenta.
void main() {
  Future<void> abrir(WidgetTester t, Widget w) async {
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(theme: temaDomismig(), home: w));
    await t.pump(const Duration(milliseconds: 500));
  }

  setUp(() => EstadoDomi.i.cerrarSesion());

  testWidgets('menú: un solo botón que cambia entre Desactivar y Activar cuenta', (t) async {
    await abrir(t, const Scaffold(body: MenuLateral()));
    expect(find.text('Desactivar cuenta'), findsOneWidget);
    expect(find.text('Activar cuenta'), findsNothing);
    expect(find.byType(Switch), findsNothing);

    await t.tap(find.text('Desactivar cuenta'));
    await t.pumpAndSettle();
    expect(EstadoDomi.i.conectado, isFalse);
    expect(find.text('Activar cuenta'), findsOneWidget);
    expect(find.text('Desactivar cuenta'), findsNothing);

    await t.tap(find.text('Activar cuenta'));
    await t.pumpAndSettle();
    expect(EstadoDomi.i.conectado, isTrue);
  });

  testWidgets('perfil no muestra cédula', (t) async {
    await abrir(t, const PerfilScreen());
    expect(find.textContaining(RegExp('c[eé]dula', caseSensitive: false)), findsNothing);
    expect(find.text('Chat'), findsOneWidget);
  });

  testWidgets('pantallas nuevas se dibujan sin errores', (t) async {
    for (final w in const [
      LoginDomiScreen(),
      BilleteraScreen(),
      HistorialScreen(),
      ConfiguracionesScreen(),
      AvisosScreen(),
      PrivacidadScreen(),
      AyudaScreen(),
      ChatScreen(),
    ]) {
      await abrir(t, w);
      expect(t.takeException(), isNull, reason: '${w.runtimeType}');
    }
  });

  testWidgets('historial filtra por Completados y Cancelados', (t) async {
    await abrir(t, const HistorialScreen());
    await t.tap(find.text('Cancelados'));
    await t.pump();
    expect(find.text('Completado'), findsNothing);
    expect(find.text('Cancelado'), findsWidgets);
  });

  test('cancelar servicio solo antes de recoger', () {
    final e = EstadoDomi.i;
    final p = e.pedidos.first;
    expect(e.aceptar(p), isNull);
    e.irARecogida();
    expect(e.cancelarServicio('Otro motivo'), isNull);
    expect(e.activo, isNull);
    expect(e.historial.first.motivo, contains('Otro motivo'));

    final q = e.pedidos.first;
    e.aceptar(q);
    e.irARecogida();
    e.confirmarRecogida();
    expect(e.cancelarServicio('Otro motivo'), isNotNull);
  });

  testWidgets('la oferta muestra los dos valores antes de aceptar', (t) async {
    final pedido = EstadoDomi.i.pedidos.first;
    await abrir(t, Scaffold(body: TarjetaPedido(
      pedido: pedido,
      nuevo: false,
      onAceptar: () {},
      onRechazar: () {},
      onVerMapa: () {},
    )));

    expect(find.text('PAGAS EN LA RECOGIDA'), findsOneWidget);
    expect(find.text(pesos(pedido.pagoRecogida)), findsOneWidget);
    expect(find.text('VALOR DEL DOMICILIO'), findsOneWidget);
    expect(find.text(pesos(pedido.domicilio.valor)), findsOneWidget);
  });

  testWidgets('la recogida con pago confirma el importe y actualiza el saldo una vez', (t) async {
    final e = EstadoDomi.i;
    final pedido = e.pedidos.first;
    e.aceptar(pedido);
    e.irARecogida();
    final saldoAntes = e.efectivo.disponible;
    await abrir(t, const Scaffold(body: PedidoActivoVista()));

    await t.tap(find.text('Confirmar recogida'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.textContaining(pesos(pedido.pagoRecogida)), findsWidgets);
    await t.tap(find.text('Volver'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(e.etapa, Etapa.recogida);
    expect(e.efectivo.disponible, saldoAntes);

    await t.tap(find.text('Confirmar recogida'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('Confirmar pago y recogida'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    e.confirmarRecogida();
    expect(e.etapa, Etapa.entrega);
    expect(e.efectivo.disponible, saldoAntes - pedido.pagoRecogida);
  });

  testWidgets('el reporte abre el chat con el pedido, la etapa y el motivo', (t) async {
    final e = EstadoDomi.i;
    final pedido = e.pedidos.first;
    e.aceptar(pedido);
    e.irARecogida();
    await abrir(t, const Scaffold(body: PedidoActivoVista()));

    final reportar = find.text('Reportar problema');
    await t.tap(reportar);
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('El pedido no está listo'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));

    final campo = t.widget<TextField>(find.byType(TextField));
    expect(campo.controller!.text, 'Pedido #${pedido.id}\nEtapa: Recogida\nMotivo: El pedido no está listo');
  });

  testWidgets('el mapa oculta los pedidos disponibles al desconectarse', (t) async {
    final e = EstadoDomi.i;
    final recogida = e.pedidos.first.recogida;
    await abrir(t, const MapaScreen());

    final buscador = find.byType(TextField);
    await t.enterText(buscador, recogida.nombre);
    await t.pump();
    await t.tap(find.text(recogida.direccion));
    await t.pump();
    expect(find.text('Ir'), findsOneWidget);

    e.cambiarConexion(false);
    await t.pump();
    expect(find.text('Ir'), findsNothing);

    await t.enterText(buscador, recogida.nombre);
    await t.pump();
    expect(find.text(recogida.direccion), findsNothing);
  });

  test('la demo restaura el pedido, conserva el efectivo y registra una sola entrega', () async {
    SharedPreferences.setMockInitialValues({});
    final e = EstadoDomi.i;
    await e.restaurarDemo();
    final pedido = e.pedidos.first;
    e.actualizarEfectivo(50000);
    expect(e.efectivo.disponible, 50000);
    e.aceptar(pedido);
    e.irARecogida();
    e.confirmarRecogida();
    e.actualizarEfectivo(30000);
    e.llegue();
    e.cerrarSesion();
    await e.restaurarDemo();

    expect(e.activo?.id, pedido.id);
    expect(e.etapa, Etapa.llegada);
    expect(e.efectivo.disponible, 30000);
    expect(e.confirmarEntrega()?.id, pedido.id);
    expect(e.confirmarEntrega(), isNull);

    e.cerrarSesion();
    await e.restaurarDemo();
    expect(e.activo, isNull);
    expect(e.historial.where((registro) => registro.id == pedido.id), hasLength(1));
    expect(e.pedidos.any((disponible) => disponible.id == pedido.id), isFalse);
  });
}
