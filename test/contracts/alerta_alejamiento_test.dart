import 'package:flutter_test/flutter_test.dart';
import 'package:central_logistica_gv/contracts/alerta_alejamiento.dart';

void main() {
  test('no alerta si nunca estuvo cerca', () {
    var cerca = estuvoCercaDelOrigen(false, 3.0);
    expect(seAlejoSinIniciar(estuvoCerca: cerca, distKm: 3.0), isFalse);
  });

  test('alerta solo al pasar de 1,5 km tras haber estado a menos de 1 km', () {
    var cerca = estuvoCercaDelOrigen(false, 0.4);
    expect(cerca, isTrue);
    expect(seAlejoSinIniciar(estuvoCerca: cerca, distKm: 1.2), isFalse);
    expect(seAlejoSinIniciar(estuvoCerca: cerca, distKm: 1.6), isTrue);
    cerca = estuvoCercaDelOrigen(cerca, 2.0); // se queda en true
    expect(cerca, isTrue);
  });

  test('sin GPS no alerta', () {
    expect(seAlejoSinIniciar(estuvoCerca: true, distKm: null), isFalse);
  });
}
