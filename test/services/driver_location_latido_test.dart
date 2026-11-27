import 'package:central_logistica_gv/services/driver_location_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final s = DriverLocationService.instance;
  final enviados = <List<double>>[];

  setUp(() {
    enviados.clear();
    s.enviar = (lat, lng) async => enviados.add([lat, lng]);
    s.fijarEstadoParaTest();
    s.configurarIntervalo(30);
  });
  tearDown(s.stop);

  test('el intervalo viene del servidor y ignora valores inválidos', () {
    s.configurarIntervalo(45);
    expect(s.intervaloSenalSeg, 45);
    s.configurarIntervalo(null);
    s.configurarIntervalo(0);
    s.configurarIntervalo('x');
    expect(s.intervaloSenalSeg, 45);
  });

  test('el latido reenvía la última posición aunque esté quieto', () async {
    s.fijarEstadoParaTest(lat: 2.44, lng: -76.6);
    await s.latir();
    expect(enviados, [[2.44, -76.6]]);
  });

  test('no duplica si ya se envió hace menos del intervalo', () async {
    s.fijarEstadoParaTest(lat: 2.44, lng: -76.6, ultimoEnvio: DateTime.now());
    await s.latir();
    expect(enviados, isEmpty);
  });

  test('stop cancela el latido', () {
    s.resume();
    expect(s.latidoActivo, isTrue);
    s.stop();
    expect(s.latidoActivo, isFalse);
  });
}
