import 'package:flutter_test/flutter_test.dart';

import 'package:central_logistica_gv/core/direccion_corta.dart';

void main() {
  test('recorta direcciones de Nominatim', () {
    expect(
      direccionCorta('Calle 13, Comuna 6, Perímetro Urbano Popayán, Popayán, Centro, Cauca, RAP Pacífico, 190003, Colombia'),
      'Calle 13, Centro',
    );
    expect(
      direccionCorta('Carrera 28A, El Mirador, Comuna 7, Perímetro Urbano Popayán, Popayán, Cauca, RAP Pacífico, 190003, Colombia'),
      'Carrera 28A, El Mirador',
    );
  });

  test('sin comas se deja igual y vacío devuelve vacío', () {
    expect(direccionCorta('Calle 10 #5-20'), 'Calle 10 #5-20');
    expect(direccionCorta(''), '');
  });
}
