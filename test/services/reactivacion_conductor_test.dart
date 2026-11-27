import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:central_logistica_gv/services/reactivacion_conductor.dart';

void main() {
  test('dos eventos producen una sola reactivación tras N segundos', () {
    fakeAsync((t) {
      var veces = 0;
      final r = ReactivacionConductor(alReactivar: () => veces++, alCambiar: (_) {});
      r.iniciar(10);
      r.iniciar(10);
      t.elapse(const Duration(seconds: 9));
      expect(veces, 0);
      t.elapse(const Duration(seconds: 2));
      expect(veces, 1);
      expect(r.activa, isFalse);
    });
  });

  test('cancelar (desconectarse) evita la reactivación; ahora la adelanta', () {
    fakeAsync((t) {
      var veces = 0;
      final r = ReactivacionConductor(alReactivar: () => veces++, alCambiar: (_) {});
      r.iniciar(10);
      r.cancelar();
      t.elapse(const Duration(seconds: 20));
      expect(veces, 0);
      r.iniciar(10);
      r.ahora();
      expect(veces, 1);
    });
  });
}
