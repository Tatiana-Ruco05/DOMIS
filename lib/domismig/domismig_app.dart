import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'marca.dart';
import 'pantallas/login_screen.dart';
import 'tema.dart';

/// App del domiciliario (DOMISMIG). Reemplaza a la app del repartidor de
/// CargaExpress en el flavor `conductor` (ver `MainApp` en `main.dart`).
/// Las pantallas antiguas del conductor siguen en `lib/screens/conductor/`
/// sin cambios; simplemente no se muestran.
class DomismigApp extends StatelessWidget {
  const DomismigApp({super.key});

  static bool _errorDetallado = false;

  /// En pruebas (debug) imprime el error completo de diseño (qué elemento
  /// se desborda y dónde), además del registro normal de la app.
  static void _detallarErrores() {
    if (!kDebugMode || _errorDetallado) return;
    _errorDetallado = true;
    final anterior = FlutterError.onError;
    FlutterError.onError = (d) {
      FlutterError.presentError(d);
      anterior?.call(d);
    };
  }

  @override
  Widget build(BuildContext context) {
    _detallarErrores();
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: Marca.nombre,
      locale: const Locale('es', 'CO'),
      supportedLocales: const [Locale('es', 'CO'), Locale('es')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: temaDomismig(),
      home: const LoginDomiScreen(),
    );
  }
}
