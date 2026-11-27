import 'package:flutter_test/flutter_test.dart';

import 'package:central_logistica_gv/screens/home_by_role.dart';
import 'package:central_logistica_gv/screens/shared/panel_web_screen.dart';

void main() {
  test('moderador y admin van a la pantalla del panel web', () {
    expect(homeScreenFor(homeDestinoFor(rol: 'cliente', esModerador: true)), isA<PanelWebScreen>());
    expect(homeScreenFor(homeDestinoFor(rol: 'admin')), isA<PanelWebScreen>());
    expect(homeScreenFor(homeDestinoFor(rol: 'moderador')), isA<PanelWebScreen>());
  });
}
