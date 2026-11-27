import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:central_logistica_gv/services/api_client.dart';

void main() {
  testWidgets('clearTokens vacía las fotos en memoria y las preferencias del usuario que sale', (tester) async {
    SharedPreferences.setMockInitialValues({
      'auth_token': 't',
      'portada_perfil_cliente': 'purace',
      'recent_addresses': '[]',
    });
    final cache = PaintingBinding.instance.imageCache;
    cache.clear();
    // Una foto ya decodificada, como queda el avatar tras mostrarse.
    final imagen = await tester.runAsync(() => createTestImage(width: 1, height: 1));
    final completer = OneFrameImageStreamCompleter(
      SynchronousFuture(ImageInfo(image: imagen!)),
    );
    cache.putIfAbsent(const NetworkImage('http://x/avatar-1.jpg'), () => completer);
    expect(cache.currentSize, 1);

    await ApiClient.instance.clearTokens();

    expect(cache.currentSize, 0);
    expect(cache.liveImageCount, 0);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('portada_perfil_cliente'), isNull);
    expect(prefs.getString('recent_addresses'), isNull);
    expect(prefs.getString('auth_token'), isNull);
  });
}
