import 'package:flutter_test/flutter_test.dart';

import 'package:central_logistica_gv/contracts/ayuda.dart';

void main() {
  test('precio sugerido: arranque + km × tarifa, redondeado a \$1.000', () {
    expect(precioSugerido(arranque: 8000, tarifaKm: 3000, km: 5.4), 24000); // 24.200
    expect(precioSugerido(arranque: 8000, tarifaKm: 3000, km: 5.6), 25000); // 24.800
  });

  test('sin tarifa ni arranque (o sin ruta) no hay sugerido', () {
    expect(precioSugerido(arranque: 0, tarifaKm: 0, km: 10), isNull);
    expect(precioSugerido(arranque: 8000, tarifaKm: 3000, km: null), isNull);
  });

  test('tarifa por vehículo cae al default', () {
    final m = mapaTarifas({'camioneta': '2500', 'default': 2000});
    expect(tarifaPara(m, claveTarifaVehiculo('Camioneta')), 2500);
    expect(tarifaPara(m, claveTarifaVehiculo(null)), 2000);
    expect(tarifaPara(const {}, 'furgon'), 0);
  });

  test('comisión con ayuda: 75.000 + 15.000 → comisión 7.500 y neto 82.500', () {
    final c = comisionViaje(90000, montoAyuda: 15000);
    expect(c, 7500);
    expect(90000 - c, 82500);
    expect(comisionViaje(90000, montoAyuda: 15000, comisionServidor: 7000), 7000);
  });

  test('total y chip de la oferta', () {
    expect(totalOferta({'monto': 70000, 'montoAyuda': '15000'}), 85000);
    expect(totalOferta({'monto': 70000, 'montoTotal': 86000}), 86000);
    expect(textoChipAyuda({'requiereAyuda': true, 'pisoOrigen': 3, 'pisoDestino': 2}),
        'Con ayuda · recoge 3.er piso · entrega 2.º piso');
    expect(textoChipAyuda({'requiereAyuda': false}), isNull);
  });

  test('regreso vacío: pct de los km × tarifa, a \$1.000; sin pct no hay recargo', () {
    expect(recargoRegresoVacio(km: 100, tarifaKm: 2500, pct: 30), 75000);
    expect(recargoRegresoVacio(km: 10.04, tarifaKm: 2500, pct: 30), 8000); // 10,0 km -> 7.500
    expect(recargoRegresoVacio(km: 100, tarifaKm: 2500, pct: 0), 0);
    expect(recargoRegresoVacio(km: 0, tarifaKm: 2500, pct: 30), 0);
  });
}
