import 'package:flutter_test/flutter_test.dart';
import 'package:central_logistica_gv/services/background_location_service.dart';

void main() {
  test('ningun texto de la notificacion lleva guion bajo', () {
    for (final e in EstadoConductor.values) {
      final t = textoNotificacion(e, direccion: 'Calle 5 # 4-30, Centro, Popayán');
      if (t == null) {
        expect(e, EstadoConductor.desconectado);
        continue;
      }
      expect(t.titulo.contains('_'), isFalse);
      expect(t.contenido.contains('_'), isFalse);
    }
    for (final s in ['pendiente_confirmacion', 'cierre_en_revision', 'en_curso', 'conductor_en_camino', null]) {
      final t = textoNotificacion(estadoConductorDe(s))!;
      expect('${t.titulo}${t.contenido}'.contains('_'), isFalse);
    }
    expect(textoNotificacion(estadoConductorDe('pendiente_confirmacion'))!.contenido, 'Entrega enviada');
  });
}
